import AppKit
import SwiftUI

/// Fenster mit den Neuerungen: einmal nach einem Update und einmal, wenn es eine neue Version gibt.
/// Die Texte liegen je Sprache in `Notes/`: für die laufende Version im Programm, für neuere auf GitHub.
final class WhatsNew: NSObject, ObservableObject, NSWindowDelegate {
    enum Notes: Equatable { case loading, text(String), missing }

    static let shared = WhatsNew()
    private static let lastRunKey = "lastRunVersion"
    private static let announcedKey = "announcedVersion"

    @Published private(set) var version = ""
    @Published private(set) var isUpdate = false
    @Published private(set) var notes = Notes.loading
    private var window: NSWindow?

    /// Nach dem Start: Neuerungen zeigen, wenn vorher eine ältere Version lief.
    func showAfterUpdateIfNeeded() {
        guard SystemPresence.isInstalled else { return }
        let current = UpdateCheck.shared.currentVersion
        let last = UserDefaults.standard.string(forKey: Self.lastRunKey)
        UserDefaults.standard.set(current, forKey: Self.lastRunKey)
        // Bis 1.3 wurde die Version nicht gemerkt; dann zählt, ob die App schon benutzt wurde.
        guard last.map({ UpdateCheck.isNewer(current, than: $0) }) ?? SystemPresence.shared.wasUsedBefore,
              let text = Self.bundledNotes(for: Localization.shared.language) else { return }
        show(version: current, isUpdate: false, notes: .text(text))
    }

    /// Meldet eine neue Version von selbst nur einmal.
    func announce(_ version: String) {
        guard UserDefaults.standard.string(forKey: Self.announcedKey) != version else { return }
        UserDefaults.standard.set(version, forKey: Self.announcedKey)
        showUpdate(version)
    }

    func showUpdate(_ version: String) {
        show(version: version, isUpdate: true, notes: .loading)
        UpdateCheck.shared.loadNotes(for: version, language: Localization.shared.language) { [weak self] text in
            guard let self, self.isUpdate, self.version == version else { return }
            self.notes = text.map(Notes.text) ?? .missing
            self.fit()
        }
    }

    func close() { window?.close() }

    static func bundledNotes(for language: Language) -> String? {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Notes") else { return nil }
        return [language, .english].lazy
            .compactMap { try? String(contentsOf: folder.appendingPathComponent("\($0.rawValue).md"), encoding: .utf8) }.first
    }

    private func show(version: String, isUpdate: Bool, notes: Notes) {
        self.version = version
        self.isUpdate = isUpdate
        self.notes = notes
        let isNew = window == nil
        if window == nil {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.contentView = NSHostingView(rootView: WhatsNewView(model: self))
            window.isReleasedWhenClosed = false
            window.title = "Pro Notch"
            self.window = window
        }
        fit()
        if isNew || window?.isVisible == false { window?.center() }
        // Nach vorne, aber ohne beim Tippen in einem anderen Programm zu stören.
        window?.orderFrontRegardless()
    }

    /// Höhe an den Text anpassen, Oberkante bleibt stehen.
    private func fit() {
        DispatchQueue.main.async { [self] in
            guard let window, let content = window.contentView else { return }
            let top = window.frame.maxY
            window.setContentSize(content.fittingSize)
            window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
        }
    }
}

struct WhatsNewView: View {
    @ObservedObject var model: WhatsNew
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))
                    .resizable()
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)
                Text(String(format: model.isUpdate ? strings.updateAvailable : strings.whatsNewTitle, model.version))
                    .font(.title2.weight(.semibold))
            }
            switch model.notes {
            case .loading: ProgressView().controlSize(.small).frame(maxWidth: .infinity)
            case .missing: Text(strings.whatsNewMissing).foregroundStyle(.secondary)
            case .text(let text): NotesText(text: text)
            }
            HStack {
                Spacer()
                if model.isUpdate {
                    Button(strings.whatsNewLater) { model.close() }
                        .neutralTint()
                    Button(strings.updateDownload) {
                        UpdateCheck.shared.openDownload()
                        model.close()
                    }
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button(strings.guideClose) { model.close() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 420)
        .accentTheme()
    }
}

/// Einfaches Markdown: Überschriften mit „## “, Punkte mit „- “, Fettes mit „**“.
struct NotesText: View {
    let text: String

    var body: some View {
        let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // Nur lange Texte scrollen, sonst passt sich das Fenster an.
        ViewThatFits(in: .vertical) {
            list(lines)
            ScrollView { list(lines) }
        }
        .frame(maxHeight: 360)
    }

    private func list(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                if line.hasPrefix("#") {
                    Text(line.drop { $0 == "#" || $0 == " " }).font(.headline)
                } else if line.hasPrefix("- ") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(.secondary)
                        Text(Self.styled(String(line.dropFirst(2))))
                    }
                } else {
                    Text(Self.styled(line))
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func styled(_ line: String) -> AttributedString {
        var text = (try? AttributedString(markdown: line, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(line)
        // Der Text kommt teils aus dem Netz: keine Links daraus öffnen.
        text.link = nil
        return text
    }
}
