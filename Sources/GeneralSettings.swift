import AppKit
import ServiceManagement
import SwiftUI

/// Wie sich die App im System zeigt: Dock oder Menüleiste, Start beim Anmelden.
final class SystemPresence: ObservableObject {
    static let shared = SystemPresence()
    private static let menuBarKey = "showsMenuBarIcon"
    private static let askedLoginKey = "askedOpenAtLogin"

    /// An (Standard seit 1.2): Symbol in der Menüleiste, dafür keines im Dock.
    @Published var showsMenuBarIcon: Bool {
        didSet {
            guard showsMenuBarIcon != oldValue else { return }
            UserDefaults.standard.set(showsMenuBarIcon, forKey: Self.menuBarKey)
            applyActivationPolicy()
            onMenuBarIconChange?(showsMenuBarIcon)
            // Der Wechsel nimmt der App den Fokus; das offene Fenster soll vorne bleiben.
            DispatchQueue.main.async { NSApp.activate() }
        }
    }

    var onMenuBarIconChange: ((Bool) -> Void)?
    /// Vor diesem Start gab es schon Einstellungen.
    let wasUsedBefore: Bool

    private init() {
        let defaults = UserDefaults.standard
        // Wer schon eine ältere Version benutzt hat, behält sein Dock-Symbol und wird nicht gefragt.
        let isUpdate = ["notchEnabled", "extraWidth", "NSWindow Frame main"].contains { defaults.object(forKey: $0) != nil }
        wasUsedBefore = isUpdate
        if defaults.object(forKey: Self.askedLoginKey) == nil { defaults.set(isUpdate, forKey: Self.askedLoginKey) }
        if defaults.object(forKey: Self.menuBarKey) == nil { defaults.set(!isUpdate, forKey: Self.menuBarKey) }
        showsMenuBarIcon = defaults.bool(forKey: Self.menuBarKey)
    }

    /// Direkt aus dem DMG geöffnet ist die App noch nicht installiert. Fragen kommen erst danach.
    static var isInstalled: Bool {
        let path = Bundle.main.bundlePath
        return !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/")
    }

    /// Fragt beim ersten Start einmal, ob sich die App beim Anmelden öffnen soll. `next` folgt in jedem Fall.
    func askToOpenAtLoginIfNeeded(on window: NSWindow?, next: @escaping () -> Void) {
        guard let window, !UserDefaults.standard.bool(forKey: Self.askedLoginKey), Self.isInstalled else { return next() }
        let strings = Localization.shared.strings
        let alert = NSAlert()
        alert.messageText = strings.askLoginTitle
        alert.informativeText = strings.askLoginText
        alert.addButton(withTitle: strings.askLoginYes)
        alert.addButton(withTitle: strings.askLoginNo)
        NSApp.activate()
        alert.beginSheetModal(for: window) { [self] answer in
            UserDefaults.standard.set(true, forKey: Self.askedLoginKey)
            // Das nächste Fenster immer erst, wenn dieses ganz verschwunden ist.
            guard answer == .alertFirstButtonReturn else { return DispatchQueue.main.async(execute: next) }
            opensAtLogin = true
            guard loginFailed || loginStatus == .requiresApproval else { return DispatchQueue.main.async(execute: next) }
            let problem = NSAlert()
            problem.messageText = loginFailed ? strings.loginFailed : strings.loginNeedsApproval
            problem.addButton(withTitle: strings.openSettings)
            problem.addButton(withTitle: strings.cancel)
            DispatchQueue.main.async {
                problem.beginSheetModal(for: window) {
                    if $0 == .alertFirstButtonReturn { SMAppService.openSystemSettingsLoginItems() }
                    DispatchQueue.main.async(execute: next)
                }
            }
        }
    }

    /// Gespeichert ist das bei macOS, nicht in der App.
    @Published private(set) var loginStatus = SMAppService.mainApp.status
    @Published private(set) var loginFailed = false

    var opensAtLogin: Bool {
        get { loginStatus == .enabled || loginStatus == .requiresApproval }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                loginFailed = false
            } catch {
                loginFailed = true
            }
            refreshLoginStatus()
            if loginStatus == .requiresApproval || loginStatus == .enabled && newValue { loginFailed = false }
        }
    }

    func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        if loginStatus != status { loginStatus = status }
    }

    func applyActivationPolicy() {
        NSApp.setActivationPolicy(showsMenuBarIcon ? .accessory : .regular)
    }
}

/// Bildschirm mit Notch als Vorlage, damit macOS sie passend einfärbt.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: true) { _ in
            NSColor.black.set()
            let screen = NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 16, height: 12), xRadius: 2.5, yRadius: 2.5)
            screen.lineWidth = 1.5
            screen.stroke()
            NSBezierPath(roundedRect: NSRect(x: 5.5, y: 0.5, width: 7, height: 4.5), xRadius: 1.5, yRadius: 1.5).fill()
            return true
        }
        image.isTemplate = true
        return image
    }()
}

/// Symbol mit Menü in der Menüleiste. Bewusst AppKit: SwiftUIs `MenuBarExtra` mit `isInserted`
/// ließ die App unter macOS 27.3 beim Start abstürzen (Endlosschleife).
final class MenuBarItem: NSObject, NSMenuDelegate {
    private let controller: NotchController
    private var item: NSStatusItem?

    init(controller: NotchController) { self.controller = controller }

    var isShown: Bool {
        get { item != nil }
        set {
            guard newValue != isShown else { return }
            if newValue {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
                item.button?.image = MenuBarIcon.image
                item.button?.setAccessibilityLabel("Pro Notch")
                let menu = NSMenu()
                menu.autoenablesItems = false
                menu.delegate = self
                item.menu = menu
                self.item = item
            } else if let item {
                NSStatusBar.system.removeStatusItem(item)
                self.item = nil
            }
        }
    }

    // Bei jedem Öffnen neu, damit Häkchen und Sprache stimmen.
    func menuNeedsUpdate(_ menu: NSMenu) {
        let strings = Localization.shared.strings
        menu.removeAllItems()
        let toggle = add("Notch", #selector(toggleNotch), to: menu)
        toggle.state = controller.isOn ? .on : .off
        toggle.isEnabled = controller.hasCutout
        show(.toggleNotch, on: toggle)
        menu.addItem(.separator())
        show(.openApp, on: add(strings.openApp, #selector(openWindow), to: menu))
        _ = add("\(strings.settings) …", #selector(openSettings), to: menu)
        if let version = UpdateCheck.shared.newVersion {
            menu.addItem(.separator())
            _ = add("\(String(format: strings.updateAvailable, version)) …", #selector(openDownload), to: menu)
        }
        menu.addItem(.separator())
        _ = add(strings.quit, #selector(quit), to: menu)
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func show(_ action: ShortcutAction, on item: NSMenuItem) {
        guard let shortcut = ShortcutCenter.shared.shortcuts[action], shortcut.key.count == 1 else { return }
        item.keyEquivalent = shortcut.key == "␣" ? " " : shortcut.key.lowercased()
        item.keyEquivalentModifierMask = shortcut.modifiers
    }

    @objc private func toggleNotch() { controller.isOn.toggle() }

    @objc private func openWindow() { AppDelegate.showMainWindow() }

    /// Die Einstellungen von SwiftUI lassen sich von außen nur über ihren Menüpunkt (⌘,) öffnen.
    @objc private func openSettings() {
        NSApp.activate()
        guard let menu = NSApp.mainMenu?.items.first?.submenu,
              let index = menu.items.firstIndex(where: { $0.keyEquivalent == "," }) else { return }
        menu.performActionForItem(at: index)
    }

    @objc private func openDownload() { UpdateCheck.shared.newVersion.map(WhatsNew.shared.showUpdate) }

    @objc private func quit() { NSApp.terminate(nil) }
}

struct GeneralSettings: View {
    final class Model: ObservableObject {
        @Published var isConfirmingReset = false
    }

    /// Seite „Menüleiste“ der Systemeinstellungen, dort stehen die Live-Aktivitäten.
    static let islandSettingsURL = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!

    @ObservedObject var controller: NotchController
    @ObservedObject private var presence = SystemPresence.shared
    @ObservedObject private var localization = Localization.shared
    @StateObject private var model = Model()

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 14) {
            row(strings.openAtLogin, $presence.opensAtLogin)
            if presence.loginStatus == .requiresApproval || presence.loginFailed {
                VStack(alignment: .leading, spacing: 8) {
                    hint(presence.loginFailed ? strings.loginFailed : strings.loginNeedsApproval)
                    Button(strings.openSettings) { SMAppService.openSystemSettingsLoginItems() }
                        .neutralTint()
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                row(strings.menuBarIcon, $presence.showsMenuBarIcon)
                hint(strings.menuBarIconHint)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.islandMusic)
                    hint(strings.islandMusicHint)
                }
                Button(strings.openSettings) { NSWorkspace.shared.open(Self.islandSettingsURL) }
                    .neutralTint()
            }
            Divider()
            UpdateSettings()
            Divider()
            Button(strings.reset) { model.isConfirmingReset = true }
                .neutralTint()
                .confirmationDialog(strings.resetQuestion, isPresented: $model.isConfirmingReset) {
                    Button(strings.reset, role: .destructive) { controller.resetToDefaults() }
                    Button(strings.cancel, role: .cancel) {}
                } message: {
                    Text(strings.resetDetails)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding([.horizontal, .bottom], 24)
        .padding(.top, 16)
        .onAppear { presence.refreshLoginStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            presence.refreshLoginStatus()
        }
    }

    private func row(_ title: String, _ isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
