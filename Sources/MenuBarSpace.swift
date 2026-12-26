import AppKit
import ApplicationServices

/// Findet heraus, wie breit die Notch sein darf, ohne Menüs links oder Symbole rechts zu verdecken.
/// Braucht die Freigabe „Bedienungshilfen“. Gelesen werden nur Positionen, keine Inhalte.
final class MenuBarSpace: ObservableObject {
    @Published private(set) var isTrusted = AXIsProcessTrusted()
    /// Platz in Punkten, mittig um die Aussparung; nil = unbekannt (keine Freigabe, noch nicht gemessen).
    private(set) var availableWidth: CGFloat?
    var onChange: (() -> Void)?

    /// Abstand zum nächsten Menü oder Symbol.
    static let gap: CGFloat = 6

    private let queue = DispatchQueue(label: "local.notch.menubar", qos: .utility)
    private var timer: Timer?
    private var activation: NSObjectProtocol?
    private var isMeasuring = false
    private var pendingWider: CGFloat??
    /// Programme mit eigenem Symbol. Alle abzufragen lohnt sich nur ab und zu.
    private var iconOwners: Set<pid_t> = []
    private var knownApps: Set<pid_t> = []
    private var lastFullScan = Date.distantPast

    var isRunning: Bool {
        get { timer != nil }
        set {
            guard newValue != isRunning else { return }
            if newValue {
                let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.measure() }
                timer.tolerance = 0.2
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
                activation = NSWorkspace.shared.notificationCenter.addObserver(
                    forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
                        self?.measure()
                        // Manche Programme bauen ihre Menüs erst kurz danach auf.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self?.measure() }
                    }
                measure()
            } else {
                timer?.invalidate()
                timer = nil
                activation.map(NSWorkspace.shared.notificationCenter.removeObserver)
                activation = nil
                availableWidth = nil
                pendingWider = nil
            }
        }
    }

    /// Zeigt die Nachfrage von macOS und öffnet die passende Seite der Systemeinstellungen.
    func requestAccess() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as NSDictionary)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    private func measure() {
        let trusted = AXIsProcessTrusted()
        if isTrusted != trusted { isTrusted = trusted }
        guard trusted else { return apply(nil) }
        guard !isMeasuring, let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }),
              let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { return }
        isMeasuring = true

        // Bedienungshilfen zählen von der oberen linken Ecke des Hauptbildschirms.
        let top = NSScreen.screens[0].frame.maxY - screen.frame.maxY
        let height = max(screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top)
        let bar = CGRect(x: screen.frame.minX, y: top, width: screen.frame.width, height: height)
        let cutout = left.maxX...max(right.minX, left.maxX)

        let apps = Set(NSWorkspace.shared.runningApplications.map(\.processIdentifier))
        if apps != knownApps || Date().timeIntervalSince(lastFullScan) > 10 {
            knownApps = apps
            iconOwners = apps
            lastFullScan = Date()
        }
        let front = NSWorkspace.shared.menuBarOwningApplication?.processIdentifier
        // Die eigenen Elemente beantwortet AppKit direkt, das darf nur im Hauptthread passieren.
        let own = getpid()
        let owners = iconOwners.subtracting([own])
        let ownItems = Self.items(of: own, in: "AXExtrasMenuBar")
            + (front == own ? Self.items(of: own, in: kAXMenuBarAttribute) : [])

        queue.async { [weak self] in
            var found: Set<pid_t> = []
            var items = ownItems
            if let front, front != own { items += Self.items(of: front, in: kAXMenuBarAttribute) }
            for pid in owners {
                let icons = Self.items(of: pid, in: "AXExtrasMenuBar")
                if !icons.isEmpty { found.insert(pid) }
                items += icons
            }
            let width = Self.availableWidth(items: items, bar: bar, cutout: cutout)
            DispatchQueue.main.async {
                guard let self else { return }
                self.isMeasuring = false
                guard self.isRunning else { return }
                self.iconOwners = found
                self.apply(width)
            }
        }
    }

    /// Enger wird es sofort, breiter erst nach zwei gleichen Messungen, damit nichts zappelt.
    private func apply(_ width: CGFloat?) {
        guard width != availableWidth else {
            pendingWider = nil
            return
        }
        let isWider = if let width, let availableWidth { width > availableWidth } else { false }
        if isWider, pendingWider != .some(width) {
            pendingWider = .some(width)
            return
        }
        pendingWider = nil
        availableWidth = width
        onChange?()
    }

    /// Größte Breite mittig um die Aussparung, die kein Element berührt.
    static func availableWidth(items: [CGRect], bar: CGRect, cutout: ClosedRange<CGFloat>) -> CGFloat {
        let center = (cutout.lowerBound + cutout.upperBound) / 2
        let half = items.lazy
            // Ausgeblendete Elemente liegen außerhalb der Leiste oder sind leer.
            .filter { $0.width > 1 && $0.height > 1 && $0.width < bar.width / 2 && bar.contains(CGPoint(x: $0.midX, y: $0.midY)) }
            .compactMap { item -> CGFloat? in
                if item.midX < cutout.lowerBound { return center - item.maxX }
                if item.midX > cutout.upperBound { return item.minX - center }
                return nil // hinter der Aussparung
            }
            .min()
        guard let half else { return bar.width } // nichts im Weg
        return max((half - gap) * 2, 0).rounded(.down)
    }

    private static func items(of pid: pid_t, in attribute: String) -> [CGRect] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        guard let bar = value(app, attribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
        let children = value(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return children.compactMap { item in
            // Die Live-Aktivität ist die Island selbst, die soll verdeckt werden.
            if value(item, kAXSubroleAttribute) as? String == "AXLiveActivity" { return nil }
            return frame(of: item)
        }
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        guard let position = value(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = value(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var frame = CGRect.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &frame.size) else { return nil }
        return frame
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}
