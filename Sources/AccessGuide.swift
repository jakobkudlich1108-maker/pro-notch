import AppKit
import ApplicationServices
import SwiftUI

/// Kleines Fenster, das über den Systemeinstellungen schwebt und durch die Freigabe „Bedienungshilfen“ führt.
final class AccessGuide: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = AccessGuide()
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    @Published private(set) var isTrusted = false
    private var panel: NSPanel?
    private var timer: Timer?
    private var onChange: (() -> Void)?

    /// `onChange` meldet, sobald die Freigabe da ist.
    func show(onChange: @escaping () -> Void) {
        self.onChange = onChange
        isTrusted = AXIsProcessTrusted()
        if panel == nil {
            let content = NSHostingView(rootView: AccessGuideView(guide: self))
            let panel = NSPanel(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                                styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.contentView = content
            panel.level = .floating
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            self.panel = panel
        }
        guard let panel else { return }
        panel.title = Localization.shared.strings.guideTitle
        // Rechts am Rand, damit die Systemeinstellungen daneben Platz haben.
        if let area = (NSApp.keyWindow?.screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: area.maxX - panel.frame.width - 24, y: area.maxY - 24))
        }
        panel.orderFrontRegardless()
        startWatching()
    }

    func close() { panel?.close() }

    func openSettings() { NSWorkspace.shared.open(Self.settingsURL) }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    private func startWatching() {
        timer?.invalidate()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, self.isTrusted != AXIsProcessTrusted() else { return }
            self.isTrusted.toggle()
            self.onChange?()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}

struct AccessGuideView: View {
    @ObservedObject var guide: AccessGuide
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 16) {
            step(1, strings.guideStep1)
            Button(strings.openSettings) { guide.openSettings() }
                .neutralTint()
                .padding(.leading, 32)
            step(2, strings.guideStep2)
            step(3, strings.guideStep3)
            appIcon
                .frame(maxWidth: .infinity)
            Divider()
            HStack(spacing: 8) {
                if guide.isTrusted {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text(strings.guideDone)
                } else {
                    ProgressView().controlSize(.small)
                    Text(strings.guideWaiting).foregroundStyle(.secondary)
                }
                Spacer()
                if guide.isTrusted {
                    Button(strings.guideClose) { guide.close() }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .frame(height: 24)
        }
        .padding(24)
        .frame(width: 340)
        .accentTheme()
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .frame(width: 22, height: 22)
                .background(.primary.opacity(0.1), in: Circle())
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Lässt sich direkt in die Liste der Systemeinstellungen ziehen.
    private var appIcon: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))
                .resizable()
                .frame(width: 64, height: 64)
            Text("Pro Notch").font(.callout)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
        .accessibilityLabel("Pro Notch")
    }
}
