import AppKit

/// Lässt den Mauszeiger scheinbar unter der Notch durchlaufen.
///
/// macOS zeichnet den Zeiger immer über alle Fenster. Berührt er die Notch, wird er
/// deshalb ausgeblendet und durch ein Abbild in einem Fenster unter der Notch ersetzt.
final class CursorCover {
    /// Bereich der Notch in Bildschirmkoordinaten; nil schaltet den Effekt ab.
    var notchRect: NSRect? {
        didSet { if notchRect != oldValue { update(mouse: NSEvent.mouseLocation) } }
    }

    /// Wird bei jeder Mausbewegung mit der Position auf dem Bildschirm aufgerufen.
    var onMouseMove: ((NSPoint) -> Void)?

    private let imageView = NSImageView()
    private lazy var panel = OverlayPanel(content: imageView, level: OverlayPanel.cursorLevel)
    private var monitors: [Any] = []
    private var isHidden = false
    private var lastCursor = NSCursor.arrow
    private let canHide = CursorCover.allowHidingInBackground()

    func start() {
        guard monitors.isEmpty else { return }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in
            self?.mouseMoved(to: NSEvent.mouseLocation)
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.mouseMoved(to: NSEvent.mouseLocation)
            return event
        }) { monitors.append(m) }
    }

    func mouseMoved(to mouse: NSPoint) {
        onMouseMove?(mouse)
        update(mouse: mouse)
    }

    private func update(mouse: NSPoint) {
        // Grobe Prüfung zuerst, damit normale Mausbewegungen nichts kosten.
        guard canHide, let notchRect, notchRect.insetBy(dx: -100, dy: -100).contains(mouse) else {
            return showRealCursor()
        }
        if let current = NSCursor.currentSystem { lastCursor = current }
        let scale = Self.cursorScale
        let size = NSSize(width: lastCursor.image.size.width * scale, height: lastCursor.image.size.height * scale)
        let hotSpot = lastCursor.hotSpot
        let frame = NSRect(x: mouse.x - hotSpot.x * scale,
                           y: mouse.y + hotSpot.y * scale - size.height,
                           width: size.width, height: size.height)
        guard frame.intersects(notchRect) else { return showRealCursor() }

        imageView.imageScaling = .scaleAxesIndependently
        imageView.image = lastCursor.image
        panel.setFrame(frame, display: true)
        if !isHidden {
            panel.orderFrontRegardless()
            CGDisplayHideCursor(CGMainDisplayID())
            isHidden = true
        }
    }

    private func showRealCursor() {
        guard isHidden else { return }
        CGDisplayShowCursor(CGMainDisplayID())
        panel.orderOut(nil)
        isHidden = false
    }

    /// Zeigergröße aus den Bedienungshilfen.
    private static var cursorScale: CGFloat {
        let value = CFPreferencesCopyAppValue("mouseDriverCursorSize" as CFString, "com.apple.universalaccess" as CFString)
        return max((value as? NSNumber).map { CGFloat($0.doubleValue) } ?? 1, 1)
    }

    /// Normalerweise darf nur die aktive App den Zeiger ausblenden. Dafür gibt es keine
    /// öffentliche Schnittstelle; fehlt die private, bleibt der Zeiger einfach normal.
    private static func allowHidingInBackground() -> Bool {
        typealias MainConnection = @convention(c) () -> Int32
        typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
        let global = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let a = dlsym(global, "CGSMainConnectionID"),
              let b = dlsym(global, "CGSSetConnectionProperty") else { return false }
        let connection = unsafeBitCast(a, to: MainConnection.self)()
        return unsafeBitCast(b, to: SetProperty.self)(
            connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }
}
