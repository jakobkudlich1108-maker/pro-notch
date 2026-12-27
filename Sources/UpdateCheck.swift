import AppKit
import SwiftUI

/// Schaut auf GitHub nach, ob es eine neuere Version gibt. Lädt und installiert nichts selbst.
/// Automatisch nur, wenn der Nutzer zugestimmt hat. Gesendet wird nichts außer der Anfrage selbst.
final class UpdateCheck: ObservableObject {
    enum State: Equatable { case idle, checking, upToDate, failed }

    static let shared = UpdateCheck()
    private static let repository = "jakobkudlich1108-maker/pro-notch"
    private static let automaticKey = "checksForUpdates"
    private static let askedKey = "askedCheckForUpdates"
    private static let lastCheckKey = "lastUpdateCheck"
    private static let foundKey = "foundVersion"
    private static let interval: TimeInterval = 24 * 60 * 60

    let currentVersion: String
    @Published private(set) var state = State.idle
    /// Neuere Version, zum Beispiel „1.5“.
    @Published private(set) var newVersion: String?
    @Published var isAutomatic: Bool {
        didSet {
            guard isAutomatic != oldValue else { return }
            UserDefaults.standard.set(isAutomatic, forKey: Self.automaticKey)
            UserDefaults.standard.set(true, forKey: Self.askedKey)
            if isAutomatic { check() }
        }
    }

    var onFound: ((String) -> Void)?

    private var timer: Timer?
    private let session: URLSession

    init(currentVersion: String? = nil, session: URLSession? = nil) {
        self.currentVersion = currentVersion
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        // Ohne Cookies und Zwischenspeicher.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        self.session = session ?? URLSession(configuration: configuration)
        isAutomatic = UserDefaults.standard.bool(forKey: Self.automaticKey)
        if let found = UserDefaults.standard.string(forKey: Self.foundKey), Self.isNewer(found, than: self.currentVersion) {
            newVersion = found
        }
    }

    func start() {
        checkIfDue()
        let timer = Timer(timeInterval: 60 * 60, repeats: true) { [weak self] _ in self?.checkIfDue() }
        timer.tolerance = 5 * 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Höchstens einmal am Tag; auch dann, wenn der Mac zwischendurch geschlafen hat.
    private func checkIfDue() {
        guard isAutomatic else { return }
        let last = UserDefaults.standard.object(forKey: Self.lastCheckKey) as? Date ?? .distantPast
        // Liegt der Zeitpunkt in der Zukunft, wurde die Uhr verstellt.
        guard last > Date() || Date().timeIntervalSince(last) >= Self.interval else { return }
        check()
    }

    func check() {
        guard state != .checking else { return }
        state = .checking
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Pro Notch", forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request) { [weak self] data, response, _ in
            let isOK = (response as? HTTPURLResponse)?.statusCode == 200
            let version = isOK ? data.flatMap(Self.version(from:)) : nil
            DispatchQueue.main.async { self?.finish(with: version) }
        }.resume()
    }

    private func finish(with version: String?) {
        guard let version else {
            state = .failed
            return
        }
        UserDefaults.standard.set(Date(), forKey: Self.lastCheckKey)
        UserDefaults.standard.set(version, forKey: Self.foundKey)
        newVersion = Self.isNewer(version, than: currentVersion) ? version : nil
        state = newVersion == nil ? .upToDate : .idle
        if let newVersion { onFound?(newVersion) }
    }

    /// Lädt die Neuerungen einer Version, notfalls auf Englisch.
    func loadNotes(for version: String, language: Language, completion: @escaping (String?) -> Void) {
        let url = URL(string: "https://raw.githubusercontent.com/\(Self.repository)/v\(version)/Notes/\(language.rawValue).md")!
        session.dataTask(with: url) { [weak self] data, response, _ in
            let isOK = (response as? HTTPURLResponse)?.statusCode == 200
            let text = data.flatMap { isOK && $0.count < 20_000 ? String(data: $0, encoding: .utf8) : nil }
            DispatchQueue.main.async {
                if text == nil, language != .english, let self {
                    self.loadNotes(for: version, language: .english, completion: completion)
                } else {
                    completion(text)
                }
            }
        }.resume()
    }

    /// Öffnet die Seite der neuen Version im Browser.
    func openDownload() {
        guard let newVersion else { return }
        NSWorkspace.shared.open(Self.pageURL(for: newVersion))
    }

    /// Selbst gebaut statt aus der Antwort übernommen, damit der Link sicher zum richtigen Projekt führt.
    static func pageURL(for version: String) -> URL {
        URL(string: "https://github.com/\(repository)/releases/tag/v\(version)")!
    }

    static func version(from data: Data) -> String? {
        struct Release: Decodable { let tag_name: String }
        guard let tag = try? JSONDecoder().decode(Release.self, from: data).tag_name,
              tag.range(of: #"^v[0-9]{1,4}(\.[0-9]{1,4}){0,3}$"#, options: .regularExpression) != nil else { return nil }
        return String(tag.dropFirst())
    }

    /// Zahl für Zahl, damit 1.10 neuer ist als 1.9.
    static func isNewer(_ version: String, than other: String) -> Bool {
        let a = version.split(separator: ".").map { Int($0) ?? 0 }, b = other.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    /// Fragt einmal, ob automatisch gesucht werden darf. `next` folgt in jedem Fall.
    func askIfNeeded(on window: NSWindow?, next: @escaping () -> Void) {
        guard let window, window.isVisible, window.attachedSheet == nil,
              !UserDefaults.standard.bool(forKey: Self.askedKey), SystemPresence.isInstalled else { return next() }
        let strings = Localization.shared.strings
        let alert = NSAlert()
        alert.messageText = strings.askUpdateTitle
        alert.informativeText = strings.askUpdateText
        alert.addButton(withTitle: strings.askUpdateYes)
        alert.addButton(withTitle: strings.askLoginNo)
        alert.beginSheetModal(for: window) { [self] answer in
            UserDefaults.standard.set(true, forKey: Self.askedKey)
            if answer == .alertFirstButtonReturn { isAutomatic = true }
            DispatchQueue.main.async(execute: next)
        }
    }
}

/// Abschnitt in „Allgemein“: Schalter, Stand und Knopf.
struct UpdateSettings: View {
    @ObservedObject var updates = UpdateCheck.shared
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        let strings = localization.strings
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(strings.updateAutomatic)
                Spacer()
                Toggle(strings.updateAutomatic, isOn: $updates.isAutomatic)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            HStack {
                Text(status(strings))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if updates.newVersion != nil {
                    Button(strings.updateDownload) { updates.openDownload() }
                } else {
                    Button(strings.updateCheck) { updates.check() }
                        .neutralTint()
                        .disabled(updates.state == .checking)
                }
            }
        }
    }

    private func status(_ strings: Strings) -> String {
        if let version = updates.newVersion { return String(format: strings.updateAvailable, version) }
        return switch updates.state {
        case .idle: "Version \(updates.currentVersion)"
        case .checking: strings.updateChecking
        case .upToDate: String(format: strings.updateNone, updates.currentVersion)
        case .failed: strings.updateFailed
        }
    }
}

/// Hinweis unten im Hauptfenster, nur wenn es eine neue Version gibt.
struct UpdateBadge: View {
    @ObservedObject var updates = UpdateCheck.shared
    @ObservedObject private var localization = Localization.shared

    var body: some View {
        if let version = updates.newVersion {
            Button { WhatsNew.shared.showUpdate(version) } label: {
                Label(String(format: localization.strings.updateAvailable, version), systemImage: "arrow.down.circle")
            }
            .neutralTint()
        }
    }
}
