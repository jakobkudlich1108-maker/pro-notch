import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Tastenkombination, zum Beispiel ⌃⌥⌘N.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifierFlags: UInt
    /// Beschriftung der Taste zum Zeitpunkt der Aufnahme.
    var key: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_N), modifiers: [.control, .option, .command], key: "N")
    private static let allowed: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    init(keyCode: UInt32, modifiers: NSEvent.ModifierFlags, key: String) {
        self.keyCode = keyCode
        self.modifierFlags = modifiers.intersection(Self.allowed).rawValue
        self.key = key
    }

    /// nil, wenn die Kombination beim normalen Tippen stören würde.
    init?(event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(Self.allowed)
        let code = Int(event.keyCode)
        let isFunctionKey = Self.functionKeys[code] != nil
        guard isFunctionKey || !modifiers.isDisjoint(with: [.command, .control]) else { return nil }
        let key = Self.functionKeys[code] ?? Self.specialKeys[code]
            ?? event.characters(byApplyingModifiers: [])?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        guard !key.isEmpty else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: modifiers, key: key)
    }

    var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifierFlags) }

    func isSameKeys(as other: Shortcut) -> Bool {
        keyCode == other.keyCode && modifierFlags == other.modifierFlags
    }

    /// Reihenfolge wie in den Menüs von macOS.
    var label: String {
        [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            .filter { modifiers.contains($0.0) }.map(\.1).joined() + key
    }

    var carbonModifiers: UInt32 {
        [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .filter { modifiers.contains($0.0) }.reduce(0) { $0 | UInt32($1.1) }
    }

    /// Von macOS selbst belegt, zum Beispiel ⌘Leertaste für Spotlight.
    var isUsedBySystem: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr,
              let keys = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return keys.contains {
            ($0[kHISymbolicHotKeyEnabled as String] as? Bool) == true
                && ($0[kHISymbolicHotKeyCode as String] as? Int) == Int(keyCode)
                && ($0[kHISymbolicHotKeyModifiers as String] as? Int) == Int(carbonModifiers)
        }
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7",
        kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14",
        kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20"]
    private static let specialKeys: [Int: String] = [
        kVK_Space: "␣", kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌅", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟"]
}

/// Was sich per Kürzel auslösen lässt.
enum ShortcutAction: UInt32, CaseIterable, Identifiable {
    case toggleNotch = 1, openApp = 2

    var id: Self { self }
    var defaultsKey: String {
        switch self {
        case .toggleNotch: "toggleShortcut"
        case .openApp: "openShortcut"
        }
    }
    var standard: Shortcut? { self == .toggleNotch ? .standard : nil }

    func title(in strings: Strings) -> String {
        switch self {
        case .toggleNotch: strings.shortcutToggle
        case .openApp: strings.openApp
        }
    }
}

/// Meldet die Kürzel bei macOS an. Der Weg über Carbon braucht keine Freigabe und liest keine anderen Tasten mit.
final class ShortcutCenter: ObservableObject {
    static let shared = ShortcutCenter()

    @Published private(set) var shortcuts: [ShortcutAction: Shortcut] = [:]
    /// Für diese Aktion wird gerade eine neue Kombination aufgenommen.
    @Published private(set) var recording: ShortcutAction?
    /// Die letzte Kombination für diese Aktion ging nicht, weil sie schon vergeben ist.
    @Published private(set) var taken: ShortcutAction?
    var onPress: ((ShortcutAction) -> Void)?

    private var hotKeys: [ShortcutAction: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    private var monitor: Any?
    private var focusObserver: NSObjectProtocol?

    private init() {
        for action in ShortcutAction.allCases {
            // Gespeichert, aber leer heißt: bewusst entfernt.
            if let data = UserDefaults.standard.data(forKey: action.defaultsKey) {
                shortcuts[action] = try? JSONDecoder().decode(Shortcut.self, from: data)
            } else {
                shortcuts[action] = action.standard
            }
        }
    }

    func start() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            if let action = ShortcutAction(rawValue: id.id) { ShortcutCenter.shared.onPress?(action) }
            return noErr
        }, 1, &type, nil, &handler)
        registerAll()
    }

    func clear(_ action: ShortcutAction) {
        stopRecording()
        unregister(action)
        if taken == action { taken = nil }
        save(nil, for: action)
    }

    func startRecording(_ action: ShortcutAction) {
        stopRecording()
        // Sonst würden die bisherigen Kürzel beim Drücken auslösen.
        ShortcutAction.allCases.forEach(unregister)
        taken = nil
        recording = action
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
        focusObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] _ in self?.stopRecording() }
    }

    func stopRecording() {
        guard recording != nil else { return }
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        focusObserver.map(NotificationCenter.default.removeObserver)
        focusObserver = nil
        recording = nil
        registerAll()
    }

    func record(_ event: NSEvent) {
        guard let action = recording else { return }
        let plain = event.modifierFlags.isDisjoint(with: [.command, .control, .option, .shift])
        if plain, Int(event.keyCode) == kVK_Escape {
            taken = nil
            return stopRecording()
        }
        if plain, Int(event.keyCode) == kVK_Delete { return clear(action) }
        guard let new = Shortcut(event: event) else { return NSSound.beep() }
        let isOwn = shortcuts.contains { $0.key != action && $0.value.isSameKeys(as: new) }
        guard !isOwn, !new.isUsedBySystem, register(new, for: action) else {
            taken = action
            return NSSound.beep()
        }
        taken = nil
        save(new, for: action)
        stopRecording()
    }

    private func save(_ shortcut: Shortcut?, for action: ShortcutAction) {
        shortcuts[action] = shortcut
        let data = shortcut.flatMap { try? JSONEncoder().encode($0) } ?? Data()
        UserDefaults.standard.set(data, forKey: action.defaultsKey)
    }

    private func registerAll() {
        for (action, shortcut) in shortcuts where hotKeys[action] == nil {
            if !register(shortcut, for: action) { taken = action }
        }
    }

    private func register(_ shortcut: Shortcut, for action: ShortcutAction) -> Bool {
        unregister(action)
        let id = EventHotKeyID(signature: 0x504E_5443, id: action.rawValue) // „PNTC“
        var hotKey: EventHotKeyRef?
        guard RegisterEventHotKey(shortcut.keyCode, shortcut.carbonModifiers, id,
                                  GetApplicationEventTarget(), 0, &hotKey) == noErr else { return false }
        hotKeys[action] = hotKey
        return true
    }

    private func unregister(_ action: ShortcutAction) {
        if let hotKey = hotKeys.removeValue(forKey: action) { UnregisterEventHotKey(hotKey) }
    }
}

struct ShortcutSettings: View {
    @ObservedObject private var center = ShortcutCenter.shared
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 14) {
            ForEach(ShortcutAction.allCases) { row($0, strings) }
            Divider()
            Text(strings.shortcutHint)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding([.horizontal, .bottom], 24)
        .padding(.top, 16)
        .onDisappear { center.stopRecording() }
    }

    /// Klick aufs Feld, dann die neue Kombination drücken.
    private func row(_ action: ShortcutAction, _ strings: Strings) -> some View {
        let isRecording = center.recording == action
        let label = center.shortcuts[action]?.label
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(action.title(in: strings))
                Spacer()
                Button {
                    isRecording ? center.stopRecording() : center.startRecording(action)
                } label: {
                    Text(isRecording ? strings.shortcutPress : label ?? strings.shortcutNone)
                        .foregroundStyle(isRecording || label == nil ? .secondary : .primary)
                        .frame(minWidth: 72)
                }
                .neutralTint()
                .accessibilityLabel(action.title(in: strings))
                .accessibilityValue(label ?? strings.shortcutNone)
                // Unsichtbar statt weg, damit die Felder untereinander stehen.
                Button { center.clear(action) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help(strings.shortcutRemove)
                    .accessibilityLabel(strings.shortcutRemove)
                    .opacity(label == nil ? 0 : 1)
                    .disabled(label == nil)
            }
            if center.taken == action {
                Text(strings.shortcutTaken)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
