import AppKit
import SwiftUI

/// Legt ein schwarzes, klickdurchlässiges Fenster über die Aussparung im Display.
final class NotchController: ObservableObject {
    private static let key = "notchEnabled"
    private static let extraWidthKey = "extraWidth"
    private static let extraHeightKey = "extraHeight"
    private static let matchesMenuBarKey = "matchesMenuBar"
    private static let reactsToPointerKey = "reactsToPointer"
    private static let pointerStrengthKey = "pointerStrength"
    private static let maxExtraWidthKey = "maxExtraWidth"
    private static let durationKey = "animationDuration"
    private static let cornerRadiusKey = "cornerRadius"
    private static let usesIndividualCornersKey = "usesIndividualCorners"
    private static let individualCornersKey = "individualCorners"

    /// Abweichung von der Größe der Aussparung in Punkten.
    /// Bei der 59 pt breiten Pille ergibt das 60 bis 300 pt.
    static let extraWidthRange: ClosedRange<Double> = 1...241
    static let extraHeightRange: ClosedRange<Double> = -8...40

    @Published var isOn = UserDefaults.standard.bool(forKey: NotchController.key) {
        didSet {
            UserDefaults.standard.set(isOn, forKey: Self.key)
            updateMeasuring()
            if isOn != oldValue { update(animated: true) }
        }
    }
    /// Standard: 4 pt Überstand pro Seite, damit vom Rand der Pille nichts zu sehen ist.
    @Published var extraWidth = max(
        UserDefaults.standard.object(forKey: NotchController.extraWidthKey) as? Double ?? 8,
        NotchController.extraWidthRange.lowerBound
    ) {
        didSet {
            UserDefaults.standard.set(extraWidth, forKey: Self.extraWidthKey)
            update()
        }
    }
    @Published var extraHeight = UserDefaults.standard.object(forKey: NotchController.extraHeightKey) as? Double ?? 0 {
        didSet {
            UserDefaults.standard.set(extraHeight, forKey: Self.extraHeightKey)
            update()
        }
    }
    /// Ist das an, richten sich Höhe und Breite nach der Menüleiste; `extraHeight` und `extraWidth` ruhen.
    @Published var matchesMenuBar = UserDefaults.standard.bool(forKey: NotchController.matchesMenuBarKey) {
        didSet {
            UserDefaults.standard.set(matchesMenuBar, forKey: Self.matchesMenuBarKey)
            updateMeasuring()
            update()
        }
    }
    /// Obergrenze für die automatische Breite, wie `extraWidth` gegenüber der Aussparung.
    @Published var maxExtraWidth = UserDefaults.standard.object(forKey: NotchController.maxExtraWidthKey) as? Double ?? 121 {
        didSet {
            UserDefaults.standard.set(maxExtraWidth, forKey: Self.maxExtraWidthKey)
            update()
        }
    }
    let menuBarSpace = MenuBarSpace()
    /// Um so viel ist die Menüleiste höher als die Aussparung.
    @Published private(set) var menuBarExtraHeight: Double = 0
    /// Rundung der unteren Ecken in Punkten; die oberen Rundungen wachsen mit.
    static let cornerRadiusRange: ClosedRange<Double> = 0...20
    @Published var cornerRadius = UserDefaults.standard.object(forKey: NotchController.cornerRadiusKey) as? Double ?? 10 {
        didSet {
            UserDefaults.standard.set(cornerRadius, forKey: Self.cornerRadiusKey)
            update()
        }
    }
    /// Ist das an, gelten die vier einzelnen Werte statt `cornerRadius`.
    @Published var usesIndividualCorners = UserDefaults.standard.bool(forKey: NotchController.usesIndividualCornersKey) {
        didSet {
            UserDefaults.standard.set(usesIndividualCorners, forKey: Self.usesIndividualCornersKey)
            // Beim ersten Mal mit der aktuellen Form anfangen, damit nichts springt.
            if usesIndividualCorners, UserDefaults.standard.array(forKey: Self.individualCornersKey) == nil {
                individualCorners = CornerRadii(uniform: cornerRadius)
            }
            update()
        }
    }
    @Published var individualCorners = CornerRadii(
        stored: UserDefaults.standard.array(forKey: NotchController.individualCornersKey) as? [Double]
    ) ?? CornerRadii(uniform: 10) {
        didSet {
            UserDefaults.standard.set(individualCorners.stored, forKey: Self.individualCornersKey)
            update()
        }
    }
    /// Dauer der Animation in Sekunden.
    static let durationRange: ClosedRange<Double> = 0.1...10
    @Published var duration = UserDefaults.standard.object(forKey: NotchController.durationKey) as? Double ?? 0.2 {
        didSet { UserDefaults.standard.set(duration, forKey: Self.durationKey) }
    }
    /// Ob die Notch dem Zeiger entgegenkommt und ihm beim Verlassen folgt.
    @Published var reactsToPointer = UserDefaults.standard.object(forKey: NotchController.reactsToPointerKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(reactsToPointer, forKey: Self.reactsToPointerKey)
            if !reactsToPointer { placeNotch(notchRect) }
        }
    }
    /// Stärke dieser Bewegung in Prozent.
    static let pointerStrengthRange: ClosedRange<Double> = 10...200
    @Published var pointerStrength = UserDefaults.standard.object(forKey: NotchController.pointerStrengthKey) as? Double ?? 100 {
        didSet { UserDefaults.standard.set(pointerStrength, forKey: Self.pointerStrengthKey) }
    }
    /// Größe der Aussparung; nil, wenn kein Display eine hat.
    @Published private(set) var cutoutSize: CGSize? = .zero
    var hasCutout: Bool { cutoutSize != nil }

    private let model = NotchModel()
    private var panel: OverlayPanel?
    let cursorCover = CursorCover()

    /// Ruheposition der Notch auf dem Bildschirm; nil, wenn sie aus ist.
    private var notchRect: NSRect?
    /// Der Zeiger war in der Notch und zieht sie beim Verlassen mit.
    private var isHoldingNotch = false
    private var releaseWork: DispatchWorkItem?
    private var lastMouse = NSPoint.zero

    func start() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in self?.update() }
        cursorCover.onMouseMove = { [weak self] in self?.pullNotch(toward: $0) }
        cursorCover.start()
        menuBarSpace.onChange = { [weak self] in self?.update(resizing: true) }
        updateMeasuring()
        update()
    }

    private func updateMeasuring() {
        menuBarSpace.isRunning = isOn && matchesMenuBar
    }

    /// Breite über die Aussparung hinaus. Die Pille bleibt immer verdeckt, auch wenn es eng wird.
    private func currentExtraWidth(cutout: CGFloat) -> Double {
        guard matchesMenuBar else { return extraWidth }
        // Ohne Messung lieber die eigene Breite als Symbole verdecken.
        guard let available = menuBarSpace.availableWidth else { return min(extraWidth, maxExtraWidth) }
        return max(min(maxExtraWidth, available - cutout), Self.extraWidthRange.lowerBound)
    }

    /// Form, Dauer und Mausanimation wie nach der Installation. An/aus, Sprache und Farbe bleiben.
    func resetToDefaults() {
        matchesMenuBar = false
        maxExtraWidth = 121
        extraWidth = 8
        extraHeight = 0
        cornerRadius = 10
        individualCorners = CornerRadii(uniform: 10)
        usesIndividualCorners = false
        duration = 0.2
        reactsToPointer = true
        pointerStrength = 100
        // Damit die einzelnen Ecken beim nächsten Mal wieder mit der aktuellen Form anfangen.
        UserDefaults.standard.removeObject(forKey: Self.individualCornersKey)
    }

    private func update(animated: Bool = false, resizing: Bool = false) {
        let screen = NSScreen.screens.first { Self.cutout(on: $0) != nil }
        let cutout = screen.flatMap(Self.cutout)
        if cutoutSize != cutout?.size { cutoutSize = cutout?.size }
        guard let screen, let cutout else {
            model.progress = 0
            panel?.orderOut(nil)
            placeNotch(nil)
            return
        }
        let menuBarExtraHeight = Self.menuBarHeight(on: screen) - cutout.height
        if self.menuBarExtraHeight != menuBarExtraHeight { self.menuBarExtraHeight = menuBarExtraHeight }
        model.cutoutSize = cutout.size
        model.corners = usesIndividualCorners ? individualCorners : CornerRadii(uniform: cornerRadius)
        let notchSize = CGSize(width: cutout.width + currentExtraWidth(cutout: cutout.width),
                               height: cutout.height + (matchesMenuBar ? menuBarExtraHeight : extraHeight))
        if resizing {
            guard notchSize != model.notchSize else { return }
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { model.notchSize = notchSize }
        } else {
            model.notchSize = notchSize
        }
        placeNotch(isOn ? NSRect(x: cutout.midX - model.notchSize.width / 2,
                                 y: cutout.maxY - model.notchSize.height,
                                 width: model.notchSize.width,
                                 height: model.notchSize.height) : nil)
        let animated = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if isOn {
            let panel = self.panel ?? makePanel()
            self.panel = panel
            panel.setFrame(panelFrame(for: cutout), display: true)
            panel.orderFrontRegardless()
            // Nur die Größe hat sich geändert; eine laufende Einschalt-Animation nicht abbrechen.
            if resizing { return }
            guard animated else {
                model.progress = 1
                return
            }
            // Erst den Startzustand zeichnen, dann von dort aus animieren.
            DispatchQueue.main.async { [self] in
                guard isOn else { return }
                withAnimation(.easeInOut(duration: duration)) { model.progress = 1 }
            }
        } else if animated {
            withAnimation(.easeInOut(duration: duration)) {
                model.progress = 0
            } completion: { [weak self] in
                // Zwischenzeitlich wieder eingeschaltet? Dann stehen lassen.
                guard let self, !self.isOn else { return }
                self.panel?.orderOut(nil)
            }
        } else {
            model.progress = 0
            panel?.orderOut(nil)
        }
    }

    // MARK: Anziehung und Mitziehen durch die Maus

    /// Größte Dehnung beim Herausziehen: seitlich (width) und nach unten (height).
    private static let maxStretch = CGSize(width: 9, height: 5)
    /// Ab diesem Abstand reißt die Notch vom Zeiger ab und federt zurück.
    private static let releaseDistance: CGFloat = 45
    /// Ab diesem Abstand kommt die Notch einem Zeiger entgegen, der sich nähert.
    private static let attractDistance: CGFloat = 20
    /// Rechnerischer Wert bei Abstand 0. Weil die Notch nie über den Zeiger hinausgeht,
    /// sind es sichtbar höchstens etwa 4,6 pt seitlich und 5 pt nach unten.
    private static let maxAttraction = CGSize(width: 6, height: 6.7)

    private func placeNotch(_ rect: NSRect?) {
        cancelRelease()
        isHoldingNotch = false
        notchRect = rect
        model.pull = .zero
        cursorCover.notchRect = rect
    }

    private func pullNotch(toward mouse: NSPoint) {
        guard reactsToPointer, let rect = notchRect, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        lastMouse = mouse
        let (dx, dy, distance) = Self.offset(of: mouse, from: rect)

        if distance == 0 {
            cancelRelease()
            isHoldingNotch = true
            if model.pull != .zero { setPull(.zero, animation: .spring(duration: 0.3, bounce: 0.3)) }
            return
        }
        guard isHoldingNotch else {
            // Ein laufendes Zurückfedern nicht unterbrechen.
            guard releaseWork == nil else { return }
            let target = attraction(toward: mouse, from: rect)
            if model.pull != target { setPull(target, animation: .spring(duration: 0.25, bounce: 0.2)) }
            return
        }

        // Wie ein Gummiband: je weiter weg, desto weniger gibt die Notch noch nach.
        let stretch = (1 - exp(-distance / 18)) * pointerStrength / 100
        let pull = CGSize(width: dx / distance * stretch * Self.maxStretch.width,
                          height: dy / distance * stretch * Self.maxStretch.height)
        if distance < Self.releaseDistance {
            setPull(pull, animation: .interactiveSpring(duration: 0.12))
            releasePull(after: 0.25) // auch loslassen, wenn der Zeiger stehen bleibt
        } else {
            isHoldingNotch = false
            if model.pull == .zero {
                // Schnelle Bewegung ohne Zwischenschritt: kurz mitziehen, dann zurück.
                setPull(pull, animation: .easeOut(duration: 0.1))
                releasePull(after: 0.1)
            } else {
                releasePull(after: 0)
            }
        }
    }

    /// Abstand des Zeigers zum Rand der Notch; 0, wenn er darin ist.
    private static func offset(of mouse: NSPoint, from rect: NSRect) -> (dx: CGFloat, dy: CGFloat, distance: CGFloat) {
        let dx = mouse.x < rect.minX ? mouse.x - rect.minX : max(mouse.x - rect.maxX, 0)
        let dy = max(rect.minY - mouse.y, 0)
        return (dx, dy, hypot(dx, dy))
    }

    /// Je näher der Zeiger, desto stärker, aber nie über ihn hinaus.
    private func attraction(toward mouse: NSPoint, from rect: NSRect) -> CGSize {
        let (dx, dy, distance) = Self.offset(of: mouse, from: rect)
        guard distance > 0, distance < Self.attractDistance else { return .zero }
        let closeness = (1 - distance / Self.attractDistance) * pointerStrength / 100
        return CGSize(width: dx / distance * min(Self.maxAttraction.width * closeness, distance),
                      height: dy / distance * min(Self.maxAttraction.height * closeness, distance))
    }

    private func cancelRelease() {
        releaseWork?.cancel()
        releaseWork = nil
    }

    private func releasePull(after delay: Double) {
        cancelRelease()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let rect = self.notchRect else { return }
            self.releaseWork = nil
            self.isHoldingNotch = false
            // Bleibt der Zeiger ganz nah stehen, zieht er die Notch weiter leicht an.
            self.setPull(self.attraction(toward: self.lastMouse, from: rect),
                         animation: .spring(duration: 0.45, bounce: 0.3))
        }
        releaseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func setPull(_ pull: CGSize, animation: Animation) {
        withAnimation(animation) { model.pull = pull }
        guard let rect = notchRect else { return }
        cursorCover.notchRect = NSRect(x: rect.minX + min(pull.width, 0), y: rect.minY - pull.height,
                                       width: rect.width + abs(pull.width), height: rect.height + pull.height)
    }

    private func makePanel() -> OverlayPanel {
        let hosting = NSHostingView(rootView: NotchView(model: model))
        hosting.safeAreaRegions = [] // die Aussparung soll den Inhalt nicht verschieben
        return OverlayPanel(content: hosting, level: OverlayPanel.notchLevel)
    }

    /// Bereich zwischen den beiden Menüleisten-Hälften, bis zum oberen Rand.
    private static func cutout(on screen: NSScreen) -> NSRect? {
        guard screen.safeAreaInsets.top > 0,
              let left = screen.auxiliaryTopLeftArea,
              let right = screen.auxiliaryTopRightArea,
              right.minX > left.maxX else { return nil }
        let height = screen.safeAreaInsets.top
        return NSRect(x: left.maxX, y: screen.frame.maxY - height,
                      width: right.minX - left.maxX, height: height)
    }

    /// Blendet sich die Menüleiste automatisch aus, zählt sie nicht zum belegten Bereich.
    /// Dann gilt die Höhe der Aussparung, damit die Pille verdeckt bleibt.
    private static func menuBarHeight(on screen: NSScreen) -> CGFloat {
        max(screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top)
    }

    /// Mittig über der Aussparung, oben bündig. Der Rand lässt Platz für die
    /// äußeren Rundungen und das Mitziehen.
    private func panelFrame(for cutout: NSRect) -> NSRect {
        let margin: CGFloat = 40
        // Bei automatischer Breite gleich genug Platz, damit das Fenster beim Anpassen nicht mitspringt.
        let widest = matchesMenuBar ? max(cutout.width + Self.extraWidthRange.upperBound, model.notchSize.width) : model.notchSize.width
        let width = widest + 2 * margin
        let height = max(model.notchSize.height, cutout.height) + margin
        return NSRect(x: cutout.midX - width / 2, y: cutout.maxY - height,
                      width: width, height: height)
    }
}

/// Rundungen der vier Ecken. Oben laufen sie nach außen in den Displayrand, unten nach innen.
struct CornerRadii: Equatable {
    var topLeft: Double
    var topRight: Double
    var bottomLeft: Double
    var bottomRight: Double

    /// Ein gemeinsamer Wert; oben etwas kleiner, das wirkt stimmiger.
    init(uniform radius: Double) {
        topLeft = (radius * 0.6).rounded()
        topRight = topLeft
        bottomLeft = radius
        bottomRight = radius
    }

    init?(stored: [Double]?) {
        guard let stored, stored.count == 4 else { return nil }
        (topLeft, topRight, bottomLeft, bottomRight) = (stored[0], stored[1], stored[2], stored[3])
    }

    var stored: [Double] { [topLeft, topRight, bottomLeft, bottomRight] }
}

final class NotchModel: ObservableObject {
    /// 0 = Pille, 1 = fertige Notch.
    @Published var progress: CGFloat = 0
    @Published var cutoutSize = CGSize.zero
    @Published var notchSize = CGSize.zero
    @Published var corners = CornerRadii(uniform: 10)
    /// Dehnung zum Zeiger hin: Breite nach links (−) oder rechts (+), Höhe nach unten.
    @Published var pull = CGSize.zero
}

private struct NotchView: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        NotchShape(progress: model.progress, cutoutSize: model.cutoutSize, notchSize: model.notchSize,
                   corners: model.corners, pull: model.pull)
            .fill(.black)
            .ignoresSafeArea()
    }
}

/// Durchsichtiges, klickdurchlässiges Fenster über der Menüleiste auf allen Spaces.
final class OverlayPanel: NSPanel {
    static let notchLevel = NSWindow.Level.screenSaver
    static let cursorLevel = NSWindow.Level(rawValue: notchLevel.rawValue - 1)

    init(content: NSView, level: NSWindow.Level) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        contentView = content
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // Sonst schiebt macOS das Fenster unter die Menüleiste.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Die Notch steht fest an ihrem Platz. Sichtbar ist nur, was die von der Pille aus
/// in alle Richtungen gleich schnell wachsende Fläche schon erreicht hat.
struct NotchShape: Shape {
    var progress: CGFloat
    var cutoutSize: CGSize
    var notchSize: CGSize
    var corners: CornerRadii
    var pull: CGSize

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGSize.AnimatableData, CGSize.AnimatableData>> {
        get { AnimatablePair(progress, AnimatablePair(pull.animatableData, notchSize.animatableData)) }
        set {
            progress = newValue.first
            pull.animatableData = newValue.second.first
            notchSize.animatableData = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let notch = notchPath(in: rect)
        if progress >= 1 { return notch }

        // Start etwas kleiner als die echte Pille, damit er hinter ihr verborgen ist.
        let startRadius = cutoutSize.height / 4
        let centerY = rect.minY + cutoutSize.height / 2
        let halfCore = max(cutoutSize.width / 2 - 5 - startRadius, 0)

        // Endradius: Abstand der Pillen-Mittellinie zur entferntesten Notch-Ecke.
        let dx = max(notchSize.width / 2 + max(corners.topLeft, corners.topRight) - halfCore, 0)
        let dy = max(cutoutSize.height / 2, abs(notchSize.height - cutoutSize.height / 2))
        let endRadius = max(hypot(dx, dy), startRadius)
        let radius = startRadius + (endRadius - startRadius) * max(progress, 0)

        let fill = Path(roundedRect: CGRect(x: rect.midX - halfCore - radius, y: centerY - radius,
                                            width: 2 * (halfCore + radius), height: 2 * radius),
                        cornerRadius: radius, style: .circular)
        return notch.intersection(fill)
    }

    private func notchPath(in rect: CGRect) -> Path {
        let topLeft = min(corners.topLeft, notchSize.height), topRight = min(corners.topRight, notchSize.height)
        // Unten nur so rund, wie neben der oberen Rundung noch Platz ist.
        let bottomLeft = min(corners.bottomLeft, notchSize.width / 2, notchSize.height - topLeft)
        let bottomRight = min(corners.bottomRight, notchSize.width / 2, notchSize.height - topRight)
        // Gedehnt wird nur nach außen, damit die Pille immer verdeckt bleibt.
        let left = rect.midX - notchSize.width / 2 + min(pull.width, 0)
        let right = rect.midX + notchSize.width / 2 + max(pull.width, 0)
        let top = rect.minY, bottom = rect.minY + notchSize.height + max(pull.height, -2)
        var p = Path()
        p.move(to: CGPoint(x: left - topLeft, y: top))
        p.addQuadCurve(to: CGPoint(x: left, y: top + topLeft), control: CGPoint(x: left, y: top))
        p.addLine(to: CGPoint(x: left, y: bottom - bottomLeft))
        p.addQuadCurve(to: CGPoint(x: left + bottomLeft, y: bottom), control: CGPoint(x: left, y: bottom))
        p.addLine(to: CGPoint(x: right - bottomRight, y: bottom))
        p.addQuadCurve(to: CGPoint(x: right, y: bottom - bottomRight), control: CGPoint(x: right, y: bottom))
        p.addLine(to: CGPoint(x: right, y: top + topRight))
        p.addQuadCurve(to: CGPoint(x: right + topRight, y: top), control: CGPoint(x: right, y: top))
        p.closeSubpath()
        return p
    }
}
