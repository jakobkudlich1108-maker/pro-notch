import SwiftUI

enum AccentTheme: String, CaseIterable, Identifiable {
    case system, blue, purple, pink, red, orange, yellow, green, graphite

    var id: String { rawValue }

    /// nil übernimmt die Akzentfarbe aus den Systemeinstellungen.
    var color: Color? {
        switch self {
        case .system: nil
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .graphite: .gray
        }
    }

    func name(in strings: Strings) -> String {
        strings.colorNames[Self.allCases.firstIndex(of: self)!]
    }
}

final class Appearance: ObservableObject {
    static let shared = Appearance()
    private static let key = "accentTheme"

    @Published var accent = UserDefaults.standard.string(forKey: Appearance.key)
        .flatMap(AccentTheme.init) ?? .system {
        didSet { UserDefaults.standard.set(accent.rawValue, forKey: Self.key) }
    }
}

private struct AccentTint: ViewModifier {
    @ObservedObject private var appearance = Appearance.shared

    func body(content: Content) -> some View {
        content.tint(appearance.accent.color)
    }
}

extension View {
    /// Färbt Regler, Schalter und Knöpfe in der gewählten Akzentfarbe.
    func accentTheme() -> some View { modifier(AccentTint()) }

    /// Für Nebenknöpfe, die grau bleiben sollen.
    func neutralTint() -> some View { tint(nil as Color?) }
}

/// Reihe mit Farbkreisen, die gewählte Farbe trägt ein Häkchen.
struct AccentPicker: View {
    @ObservedObject private var appearance = Appearance.shared
    let strings: Strings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(strings.accentColor)
                Spacer()
                Text(appearance.accent.name(in: strings)).foregroundStyle(.secondary)
            }
            HStack(spacing: 0) {
                ForEach(AccentTheme.allCases) { theme in
                    if theme != .system { Spacer(minLength: 0) }
                    swatch(theme)
                }
            }
        }
    }

    private func swatch(_ theme: AccentTheme) -> some View {
        let isSelected = appearance.accent == theme
        return Button {
            appearance.accent = theme
        } label: {
            Circle()
                .fill(theme.color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(
                    AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center)))
                .frame(width: 24, height: 24)
                .overlay {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(theme == .yellow ? .black : .white)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(theme.name(in: strings))
        .accessibilityLabel(theme.name(in: strings))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
