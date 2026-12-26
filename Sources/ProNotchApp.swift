import SwiftUI

@main
struct ProNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Pro Notch", id: "main") {
            ContentView(controller: delegate.controller)
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(controller: delegate.controller)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = NotchController()
    private lazy var menuBarItem = MenuBarItem(controller: controller)

    func applicationWillFinishLaunching(_ notification: Notification) {
        SystemPresence.shared.applyActivationPolicy()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
        SystemPresence.shared.onMenuBarIconChange = { [weak self] in self?.menuBarItem.isShown = $0 }
        menuBarItem.isShown = SystemPresence.shared.showsMenuBarIcon
        // Beim Anmelden soll nur die Notch erscheinen, nicht das Fenster.
        if Self.wasLaunchedAtLogin {
            DispatchQueue.main.async { Self.mainWindow?.close() }
        } else {
            askAboutLogin(attempts: 20)
        }
    }

    /// Wartet, bis das Fenster steht; auf langsamen Macs kann das etwas dauern.
    private func askAboutLogin(attempts: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            if let window = Self.mainWindow, window.isVisible {
                SystemPresence.shared.askToOpenAtLoginIfNeeded(on: window)
            } else if attempts > 1 {
                self?.askAboutLogin(attempts: attempts - 1)
            }
        }
    }

    private static var wasLaunchedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    static var mainWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "main" }
    }

    // Die Notch zählt für macOS als sichtbares Fenster, deshalb hier selbst öffnen.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard let window = Self.mainWindow else { return true }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        return false
    }

    // Fenster schließen lässt die Notch stehen; erst Beenden entfernt sie.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct ContentView: View {
    @ObservedObject var controller: NotchController
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Toggle("Notch", isOn: $controller.isOn)
                    .toggleStyle(.switch)
                    .font(.title2.weight(.semibold))
                    .fixedSize()
                Spacer()
                AnimationButton(controller: controller)
            }
            .disabled(!controller.hasCutout)
            if let cutout = controller.cutoutSize {
                SizeControls(controller: controller, space: controller.menuBarSpace, cutout: cutout)
                    .disabled(!controller.isOn)
                CornerRow(controller: controller)
                    .disabled(!controller.isOn)
                Divider()
                ZStack(alignment: .topTrailing) {
                    IslandHelp()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    SettingsLink { Image(systemName: "gearshape") }
                        .neutralTint()
                        .help(strings.settings)
                        .accessibilityLabel(strings.settings)
                }
            } else {
                Text(strings.noCutout)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(32)
        .frame(width: 400)
        .accentTheme()
    }
}

/// Größe: entweder automatisch nach der Menüleiste oder von Hand.
struct SizeControls: View {
    @ObservedObject var controller: NotchController
    @ObservedObject var space: MenuBarSpace
    @ObservedObject private var localization = Localization.shared
    let cutout: CGSize

    var body: some View {
        let strings = localization.strings
        HStack {
            Text(strings.matchMenuBar)
            Spacer()
            Toggle(strings.matchMenuBar, isOn: $controller.matchesMenuBar)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        if controller.matchesMenuBar {
            SizeSlider(title: strings.maxWidth, base: cutout.width,
                       extra: $controller.maxExtraWidth, range: NotchController.extraWidthRange)
                .disabled(!space.isTrusted)
            if !space.isTrusted && controller.isOn {
                VStack(alignment: .leading, spacing: 8) {
                    Text(strings.accessHint)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(strings.allowAccess) { space.requestAccess() }
                        .neutralTint()
                }
            }
        } else {
            SizeSlider(title: strings.height, base: cutout.height,
                       extra: $controller.extraHeight, range: NotchController.extraHeightRange)
            SizeSlider(title: strings.width, base: cutout.width,
                       extra: $controller.extraWidth, range: NotchController.extraWidthRange)
        }
    }
}

/// Slider, der die Gesamtgröße anzeigt, aber nur die Abweichung speichert.
struct SizeSlider: View {
    let title: String
    let base: CGFloat
    @Binding var extra: Double
    let range: ClosedRange<Double>
    /// Ersetzt die Zahl, wenn sie gerade nicht gilt.
    var valueText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(valueText ?? "\(Int((base + extra).rounded())) pt")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: Binding(get: { extra }, set: { extra = $0.rounded() }), in: range)
                .accessibilityLabel(title)
        }
    }
}

/// Eingabefeld für die Animationsdauer; versteht „0,5“ und „0.5“.
struct DurationField: View {
    @Binding var duration: Double
    @StateObject private var draft = Draft()
    @ObservedObject private var localization = Localization.shared
    @FocusState private var isFocused: Bool

    /// Eingetippter Text. Kein @State, weil dessen Makro den Command Line Tools fehlt.
    private final class Draft: ObservableObject {
        @Published var text = ""
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(localization.strings.animationDuration)
                .fixedSize()
            Spacer()
            TextField(localization.strings.animationDuration, text: $draft.text)
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: 48)
                .focused($isFocused)
                .onSubmit(commit)
            Text("s").foregroundStyle(.secondary)
        }
        .onAppear { draft.text = Self.format(duration, localization.language) }
        // Gültige Werte gelten sofort, auch ohne Eingabetaste.
        .onChange(of: draft.text) {
            if let value = Self.parse(draft.text), NotchController.durationRange.contains(value) { duration = value }
        }
        .onChange(of: localization.language) { draft.text = Self.format(duration, localization.language) }
        .onChange(of: duration) { if Self.parse(draft.text) != duration { draft.text = Self.format(duration, localization.language) } }
        .onChange(of: isFocused) { if !isFocused { commit() } }
    }

    private func commit() {
        if let value = Self.parse(draft.text) {
            duration = min(max(value, NotchController.durationRange.lowerBound), NotchController.durationRange.upperBound)
        }
        draft.text = Self.format(duration, localization.language)
    }

    static func parse(_ text: String) -> Double? {
        let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
        return value?.isFinite == true ? value : nil
    }

    static func format(_ value: Double, _ language: Language) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(language.locale))
    }
}

/// Erklärt, wie man die Anzeigen der Island in macOS abschaltet, und öffnet die Seite.
struct IslandHelp: View {
    final class Model: ObservableObject {
        @Published var isExpanded = false
    }

    // Seite „Menüleiste“ der Systemeinstellungen
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!

    @StateObject private var model: Model
    @ObservedObject private var localization = Localization.shared

    init(model: @autoclosure @escaping () -> Model = Model()) {
        _model = StateObject(wrappedValue: model())
    }

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 12) {
            Button {
                model.isExpanded.toggle()
            } label: {
                Label(strings.helpTitle, systemImage: "questionmark.circle")
            }
            .neutralTint()
            if model.isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    Text(strings.helpIntro)
                    Text(strings.helpStep1)
                    Text(strings.helpStep2)
                    Text(strings.helpStep3)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Button(strings.openSettings) { NSWorkspace.shared.open(Self.settingsURL) }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

/// Öffnet das Menü mit allem, was sich an der Notch bewegt.
struct AnimationButton: View {
    private final class MenuState: ObservableObject {
        @Published var isOpen = false
    }

    @ObservedObject var controller: NotchController
    @StateObject private var menu = MenuState()
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        HStack(spacing: 8) {
            Text(localization.strings.animations)
            Button {
                menu.isOpen.toggle()
            } label: {
                Image(systemName: "chevron.right")
            }
            .neutralTint()
            .help(localization.strings.animations)
            .accessibilityLabel(localization.strings.animations)
            .popover(isPresented: $menu.isOpen, arrowEdge: .trailing) {
                AnimationMenu(controller: controller)
            }
        }
    }
}

struct AnimationMenu: View {
    @ObservedObject var controller: NotchController
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 16) {
            Text(strings.animations)
                .font(.headline)
            DurationField(duration: $controller.duration)
            Divider()
            HStack {
                Text(strings.pointerAnimation)
                Spacer()
                Toggle(strings.pointerAnimation, isOn: $controller.reactsToPointer)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            SizeSlider(title: strings.strength, base: 0,
                       extra: $controller.pointerStrength, range: NotchController.pointerStrengthRange,
                       valueText: "\(Int(controller.pointerStrength)) %")
                .disabled(!controller.reactsToPointer)
        }
        .padding(20)
        .frame(width: 280)
        .accentTheme()
    }
}

/// Gemeinsame Rundung mit Pfeil zum Menü für die einzelnen Ecken.
struct CornerRow: View {
    private final class MenuState: ObservableObject {
        @Published var isOpen = false
    }

    @ObservedObject var controller: NotchController
    @StateObject private var menu = MenuState()
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            SizeSlider(title: localization.strings.rounding, base: 0,
                       extra: $controller.cornerRadius, range: NotchController.cornerRadiusRange,
                       valueText: controller.usesIndividualCorners ? localization.strings.individual : nil)
                .disabled(controller.usesIndividualCorners)
            Button {
                menu.isOpen.toggle()
            } label: {
                Image(systemName: "chevron.right")
            }
            .neutralTint()
            .help(localization.strings.adjustCorners)
            .accessibilityLabel(localization.strings.adjustCorners)
            .popover(isPresented: $menu.isOpen, arrowEdge: .trailing) {
                CornerMenu(controller: controller)
            }
        }
    }
}

struct CornerMenu: View {
    @ObservedObject var controller: NotchController
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 16) {
            Toggle(localization.strings.adjustCorners, isOn: $controller.usesIndividualCorners)
                .toggleStyle(.switch)
                .font(.headline)
            Group {
                slider(strings.topLeft, \.topLeft)
                slider(strings.topRight, \.topRight)
                slider(strings.bottomLeft, \.bottomLeft)
                slider(strings.bottomRight, \.bottomRight)
            }
            .disabled(!controller.usesIndividualCorners)
        }
        .padding(20)
        .frame(width: 280)
        .accentTheme()
    }

    private func slider(_ title: String, _ corner: WritableKeyPath<CornerRadii, Double>) -> some View {
        SizeSlider(title: title, base: 0,
                   extra: $controller.individualCorners[dynamicMember: corner],
                   range: NotchController.cornerRadiusRange)
    }
}

enum SettingsTab: CaseIterable, Identifiable {
    case general, languages, personalization

    var id: Self { self }
    var icon: String {
        switch self {
        case .general: "switch.2"
        case .languages: "globe"
        case .personalization: "paintpalette"
        }
    }

    func title(in strings: Strings) -> String {
        switch self {
        case .general: strings.generalTab
        case .languages: strings.languagesTab
        case .personalization: strings.personalizationTab
        }
    }
}

struct SettingsView: View {
    final class Model: ObservableObject {
        @Published var tab = SettingsTab.general
        @Published private(set) var isHoveringTabs = false
        private var leaveWork: DispatchWorkItem?

        /// Ändert sich beim Tabwechsel die Fensterhöhe, meldet macOS den Zeiger kurz als weg.
        /// Darum erst nach einem Moment reagieren, sonst zucken die Icons.
        func setHovering(_ isHovering: Bool) {
            leaveWork?.cancel()
            leaveWork = nil
            guard !isHovering else {
                if !isHoveringTabs { isHoveringTabs = true }
                return
            }
            let work = DispatchWorkItem { [weak self] in self?.isHoveringTabs = false }
            leaveWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
        }
    }

    @ObservedObject var controller: NotchController
    @ObservedObject private var localization = Localization.shared
    @StateObject private var model: Model

    init(controller: NotchController, model: @autoclosure @escaping () -> Model = Model()) {
        self.controller = controller
        _model = StateObject(wrappedValue: model())
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
                .padding(.top, 12)
            switch model.tab {
            case .general: GeneralSettings(controller: controller)
            case .languages: LanguageSettings()
            case .personalization: PersonalizationSettings()
            }
        }
        .frame(width: 400)
        .navigationTitle(localization.strings.settings)
        .accentTheme()
    }

    /// Bewusst klein und nur Text; die Icons kommen erst, wenn der Zeiger darüber ist.
    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(SettingsTab.allCases) { tab in
                let isSelected = model.tab == tab
                Button {
                    model.tab = tab
                } label: {
                    HStack(spacing: 4) {
                        if model.isHoveringTabs {
                            Image(systemName: tab.icon)
                                .transition(.opacity.combined(with: .scale(scale: 0.6)))
                        }
                        Text(tab.title(in: localization.strings))
                    }
                    .font(.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.primary.opacity(isSelected ? 0.1 : 0), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .onHover { model.setHovering($0) }
        .animation(.easeOut(duration: 0.15), value: model.isHoveringTabs)
        // Je nach Tab ist das Fenster anders hoch. Ohne das hier fliegen die Tabs beim Wechsel an ihren Platz.
        .geometryGroup()
    }
}

struct LanguageSettings: View {
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(localization.strings.language, selection: $localization.language) {
                ForEach(Language.allCases) { Text($0.name).tag($0) }
            }
            .neutralTint()
            Text(localization.strings.restartHint)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding([.horizontal, .bottom], 24)
        .padding(.top, 16)
    }
}

struct PersonalizationSettings: View {
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        AccentPicker(strings: localization.strings)
            .padding([.horizontal, .bottom], 24)
        .padding(.top, 16)
    }
}
