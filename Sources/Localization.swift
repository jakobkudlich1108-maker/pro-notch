import Foundation

enum Language: String, CaseIterable, Identifiable {
    case english = "en", german = "de", french = "fr", italian = "it", spanish = "es"

    var id: String { rawValue }
    var locale: Locale { Locale(identifier: rawValue) }

    /// Jede Sprache in ihrer eigenen Schreibweise.
    var name: String {
        switch self {
        case .english: "English"
        case .german: "Deutsch"
        case .french: "Français"
        case .italian: "Italiano"
        case .spanish: "Español"
        }
    }

    var strings: Strings {
        switch self {
        case .english: .english
        case .german: .german
        case .french: .french
        case .italian: .italian
        case .spanish: .spanish
        }
    }

    /// Erste unterstützte Sprache des Systems, sonst Englisch.
    static var system: Language {
        Locale.preferredLanguages.lazy.compactMap { Language(rawValue: String($0.prefix(2))) }.first ?? .english
    }
}

final class Localization: ObservableObject {
    static let shared = Localization()
    private static let key = "language"

    @Published var language = UserDefaults.standard.string(forKey: Localization.key)
        .flatMap(Language.init) ?? .system {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.key)
            // Die Menüleiste übersetzt macOS selbst, aber erst beim nächsten Start.
            UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
        }
    }

    var strings: Strings { language.strings }
}

struct Strings {
    let animationDuration, height, width, rounding, individual: String
    let noCutout: String
    let adjustCorners, topLeft, topRight, bottomLeft, bottomRight: String
    let helpTitle, helpIntro, helpStep1, helpStep2, helpStep3, openSettings: String
    let settings, language, restartHint: String
    let languagesTab, personalizationTab, accentColor: String
    /// In der Reihenfolge von `AccentTheme.allCases`.
    let colorNames: [String]

    static let english = Strings(
        animationDuration: "Animation duration", height: "Height", width: "Width",
        rounding: "Rounding", individual: "individual",
        noCutout: "No display with a Dynamic Island found.",
        adjustCorners: "Adjust corners individually",
        topLeft: "Top left", topRight: "Top right", bottomLeft: "Bottom left", bottomRight: "Bottom right",
        helpTitle: "Island still showing music?",
        helpIntro: "macOS itself shows music and other Live Activities in the island. This app can’t turn that off, but you can:",
        helpStep1: "1. Open the settings below.",
        helpStep2: "2. Scroll to “Live Activities”.",
        helpStep3: "3. Turn off the app that still appears, for example Spotify.",
        openSettings: "Open System Settings",
        settings: "Settings", language: "Language",
        restartHint: "The menu bar changes the next time you open the app.",
        languagesTab: "Languages", personalizationTab: "Personalization", accentColor: "Accent color",
        colorNames: ["System", "Blue", "Purple", "Pink", "Red", "Orange", "Yellow", "Green", "Graphite"])

    static let german = Strings(
        animationDuration: "Animationsdauer", height: "Höhe", width: "Breite",
        rounding: "Rundung", individual: "einzeln",
        noCutout: "Kein Display mit Dynamic Island gefunden.",
        adjustCorners: "Ecken einzeln anpassen",
        topLeft: "Oben links", topRight: "Oben rechts", bottomLeft: "Unten links", bottomRight: "Unten rechts",
        helpTitle: "Island zeigt noch Musik an?",
        helpIntro: "Musik und andere Live-Aktivitäten zeigt macOS selbst in der Island an. Diese App kann das nicht abschalten, du aber schon:",
        helpStep1: "1. Öffne unten die Einstellungen.",
        helpStep2: "2. Scrolle zu „Live-Aktivitäten“.",
        helpStep3: "3. Schalte die App aus, die noch erscheint, zum Beispiel Spotify.",
        openSettings: "Systemeinstellungen öffnen",
        settings: "Einstellungen", language: "Sprache",
        restartHint: "Die Menüleiste wechselt beim nächsten Öffnen der App.",
        languagesTab: "Sprachen", personalizationTab: "Personalisierung", accentColor: "Akzentfarbe",
        colorNames: ["System", "Blau", "Lila", "Pink", "Rot", "Orange", "Gelb", "Grün", "Graphit"])

    static let french = Strings(
        animationDuration: "Durée d’animation", height: "Hauteur", width: "Largeur",
        rounding: "Arrondi", individual: "individuel",
        noCutout: "Aucun écran avec Dynamic Island trouvé.",
        adjustCorners: "Régler chaque coin",
        topLeft: "En haut à gauche", topRight: "En haut à droite",
        bottomLeft: "En bas à gauche", bottomRight: "En bas à droite",
        helpTitle: "L’île affiche encore la musique ?",
        helpIntro: "C’est macOS qui affiche la musique et les autres activités en direct dans l’île. Cette app ne peut pas les désactiver, mais vous, oui :",
        helpStep1: "1. Ouvrez les réglages ci-dessous.",
        helpStep2: "2. Faites défiler jusqu’à « Activités en direct ».",
        helpStep3: "3. Désactivez l’app qui apparaît encore, par exemple Spotify.",
        openSettings: "Ouvrir les Réglages Système",
        settings: "Réglages", language: "Langue",
        restartHint: "La barre des menus changera à la prochaine ouverture de l’app.",
        languagesTab: "Langues", personalizationTab: "Personnalisation", accentColor: "Couleur d’accentuation",
        colorNames: ["Système", "Bleu", "Violet", "Rose", "Rouge", "Orange", "Jaune", "Vert", "Graphite"])

    static let italian = Strings(
        animationDuration: "Durata animazione", height: "Altezza", width: "Larghezza",
        rounding: "Arrotondamento", individual: "singoli",
        noCutout: "Nessuno schermo con Dynamic Island trovato.",
        adjustCorners: "Regola ogni angolo",
        topLeft: "In alto a sinistra", topRight: "In alto a destra",
        bottomLeft: "In basso a sinistra", bottomRight: "In basso a destra",
        helpTitle: "L’isola mostra ancora la musica?",
        helpIntro: "È macOS a mostrare la musica e le altre attività in tempo reale nell’isola. Questa app non può disattivarle, ma tu sì:",
        helpStep1: "1. Apri le impostazioni qui sotto.",
        helpStep2: "2. Scorri fino a “Attività in tempo reale”.",
        helpStep3: "3. Disattiva l’app che appare ancora, per esempio Spotify.",
        openSettings: "Apri Impostazioni di Sistema",
        settings: "Impostazioni", language: "Lingua",
        restartHint: "La barra dei menu cambierà alla prossima apertura dell’app.",
        languagesTab: "Lingue", personalizationTab: "Personalizzazione", accentColor: "Colore di risalto",
        colorNames: ["Sistema", "Blu", "Viola", "Rosa", "Rosso", "Arancione", "Giallo", "Verde", "Grafite"])

    static let spanish = Strings(
        animationDuration: "Duración de animación", height: "Altura", width: "Anchura",
        rounding: "Redondeo", individual: "individual",
        noCutout: "No se ha encontrado ninguna pantalla con Dynamic Island.",
        adjustCorners: "Ajustar cada esquina",
        topLeft: "Arriba a la izquierda", topRight: "Arriba a la derecha",
        bottomLeft: "Abajo a la izquierda", bottomRight: "Abajo a la derecha",
        helpTitle: "¿La isla aún muestra música?",
        helpIntro: "Es macOS quien muestra la música y otras actividades en directo en la isla. Esta app no puede desactivarlas, pero tú sí:",
        helpStep1: "1. Abre los ajustes aquí abajo.",
        helpStep2: "2. Desplázate hasta «Actividades en directo».",
        helpStep3: "3. Desactiva la app que aún aparece, por ejemplo Spotify.",
        openSettings: "Abrir Ajustes del Sistema",
        settings: "Ajustes", language: "Idioma",
        restartHint: "La barra de menús cambiará la próxima vez que abras la app.",
        languagesTab: "Idiomas", personalizationTab: "Personalización", accentColor: "Color de realce",
        colorNames: ["Sistema", "Azul", "Morado", "Rosa", "Rojo", "Naranja", "Amarillo", "Verde", "Grafito"])
}
