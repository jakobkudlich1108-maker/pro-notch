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
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = NotchController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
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
                DurationField(duration: $controller.duration)
            }
            .disabled(!controller.hasCutout)
            if let cutout = controller.cutoutSize {
                SizeSlider(title: strings.height, base: cutout.height,
                           extra: $controller.extraHeight, range: NotchController.extraHeightRange)
                    .disabled(!controller.isOn)
                SizeSlider(title: strings.width, base: cutout.width,
                           extra: $controller.extraWidth, range: NotchController.extraWidthRange)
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
    case languages, personalization

    var id: Self { self }
    var icon: String {
        switch self {
        case .languages: "globe"
        case .personalization: "paintpalette"
        }
    }

    func title(in strings: Strings) -> String {
        switch self {
        case .languages: strings.languagesTab
        case .personalization: strings.personalizationTab
        }
    }
}

struct SettingsView: View {
    final class Model: ObservableObject {
        @Published var tab = SettingsTab.languages
        @Published var isHoveringTabs = false
    }

    @ObservedObject private var localization = Localization.shared
    @StateObject private var model: Model

    init(model: @autoclosure @escaping () -> Model = Model()) {
        _model = StateObject(wrappedValue: model())
    }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
                .padding(.top, 12)
            switch model.tab {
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
        .onHover { model.isHoveringTabs = $0 }
        .animation(.easeOut(duration: 0.15), value: model.isHoveringTabs)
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
