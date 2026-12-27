import Foundation

enum Language: String, CaseIterable, Identifiable {
    case english = "en", german = "de", french = "fr", italian = "it", spanish = "es", russian = "ru"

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
        case .russian: "Русский"
        }
    }

    var strings: Strings {
        switch self {
        case .english: .english
        case .german: .german
        case .french: .french
        case .italian: .italian
        case .spanish: .spanish
        case .russian: .russian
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
    let animationDuration, height, width, rounding, individual, matchMenuBar, maxWidth: String
    let accessHint, allowAccess: String
    let guideTitle, guideStep1, guideStep2, guideStep3, guideWaiting, guideDone, guideClose: String
    let noCutout: String
    let adjustCorners, topLeft, topRight, bottomLeft, bottomRight: String
    let shortcutsTab, shortcutToggle, shortcutPress, shortcutNone, shortcutHint, shortcutTaken, shortcutRemove: String
    /// `updateNone` und `updateAvailable` enthalten %@ für die Version.
    let updateAutomatic, updateCheck, updateChecking, updateNone, updateFailed, updateAvailable, updateDownload: String
    let whatsNewTitle, whatsNewMissing, whatsNewLater: String
    let askUpdateTitle, askUpdateText, askUpdateYes: String
    let islandMusic, islandMusicHint, openSettings: String
    let settings, language, restartHint: String
    let languagesTab, personalizationTab, accentColor: String
    let generalTab, openAtLogin, loginNeedsApproval, loginFailed: String
    let askLoginTitle, askLoginText, askLoginYes, askLoginNo: String
    let menuBarIcon, menuBarIconHint, openApp, quit: String
    let animations, pointerAnimation, strength: String
    let reset, resetQuestion, resetDetails, cancel: String
    /// In der Reihenfolge von `AccentTheme.allCases`.
    let colorNames: [String]

    static let english = Strings(
        animationDuration: "Animation duration", height: "Height", width: "Width",
        rounding: "Rounding", individual: "individual",
        matchMenuBar: "Match the menu bar (beta)",
        maxWidth: "Maximum width",
        accessHint: "To avoid covering menus and icons, Pro Notch needs the “Accessibility” permission. It only reads their positions.",
        allowAccess: "Allow…",
        guideTitle: "Allow Accessibility",
        guideStep1: "Open “Accessibility” in System Settings.",
        guideStep2: "If an old Pro Notch is in the list, select it and remove it with “–”.",
        guideStep3: "Drag this icon into the list and turn the switch on.",
        guideWaiting: "Waiting for permission…",
        guideDone: "Done! You’re all set.",
        guideClose: "Close",
        noCutout: "No display with a Dynamic Island found.",
        adjustCorners: "Adjust corners individually",
        topLeft: "Top left", topRight: "Top right", bottomLeft: "Bottom left", bottomRight: "Bottom right",
        shortcutsTab: "Shortcuts", shortcutToggle: "Show or hide the notch",
        shortcutPress: "Press keys…",
        shortcutNone: "None",
        shortcutHint: "Click a field and press your keys. ⌘ or ⌃ must be included. Esc cancels, ⌫ removes the shortcut.",
        shortcutTaken: "This shortcut is already in use. Try another one.",
        shortcutRemove: "Remove shortcut",
        updateAutomatic: "Check for updates automatically",
        updateCheck: "Check now",
        updateChecking: "Checking…",
        updateNone: "Version %@ is up to date.",
        updateFailed: "Couldn’t check. Are you online?",
        updateAvailable: "Version %@ is available",
        updateDownload: "Download",
        whatsNewTitle: "New in version %@",
        whatsNewMissing: "You can find the details on GitHub.",
        whatsNewLater: "Later",
        askUpdateTitle: "Check for updates automatically?",
        askUpdateText: "Pro Notch then asks GitHub once a day whether there is a new version. It never installs anything by itself.",
        askUpdateYes: "Check automatically",
        islandMusic: "Music in the island",
        islandMusicHint: "macOS shows it, not Pro Notch. To turn it off, go to “Live Activities” and switch off the app, for example Spotify.",
        openSettings: "Open System Settings",
        settings: "Settings", language: "Language",
        restartHint: "The menu bar changes the next time you open the app.",
        languagesTab: "Languages", personalizationTab: "Personalization", accentColor: "Accent color",
        generalTab: "General",
        openAtLogin: "Open at login",
        loginNeedsApproval: "macOS still needs your permission. Turn on Pro Notch under “Login Items”.",
        loginFailed: "That didn’t work. Move Pro Notch to Applications and try again, or add it yourself under “Login Items”.",
        askLoginTitle: "Open Pro Notch at login?",
        askLoginText: "The notch is then back after every restart. You can change this in the settings at any time.",
        askLoginYes: "Open at login",
        askLoginNo: "Not now",
        menuBarIcon: "Menu bar icon instead of Dock icon",
        menuBarIconHint: "If the notch covers the icon, make the notch narrower or open Pro Notch from Applications.",
        openApp: "Open Pro Notch",
        quit: "Quit Pro Notch",
        animations: "Animations",
        pointerAnimation: "React to the pointer",
        strength: "Strength",
        reset: "Reset",
        resetQuestion: "Reset the notch?",
        resetDetails: "Size, rounding, animation duration and pointer reaction return to their defaults.",
        cancel: "Cancel",
        colorNames: ["System", "Blue", "Purple", "Pink", "Red", "Orange", "Yellow", "Green", "Graphite"])

    static let german = Strings(
        animationDuration: "Animationsdauer", height: "Höhe", width: "Breite",
        rounding: "Rundung", individual: "einzeln",
        matchMenuBar: "An Menüleiste anpassen (Beta)",
        maxWidth: "Maximale Breite",
        accessHint: "Damit die Notch keine Menüs und Symbole verdeckt, braucht Pro Notch die Freigabe „Bedienungshilfen“. Gelesen werden nur deren Positionen.",
        allowAccess: "Freigeben …",
        guideTitle: "Bedienungshilfen freigeben",
        guideStep1: "Öffne „Bedienungshilfen“ in den Systemeinstellungen.",
        guideStep2: "Steht dort schon ein altes Pro Notch, markiere es und entferne es mit „–“.",
        guideStep3: "Zieh dieses Symbol in die Liste und schalte es ein.",
        guideWaiting: "Warte auf die Freigabe …",
        guideDone: "Geschafft, alles bereit!",
        guideClose: "Fertig",
        noCutout: "Kein Display mit Dynamic Island gefunden.",
        adjustCorners: "Ecken einzeln anpassen",
        topLeft: "Oben links", topRight: "Oben rechts", bottomLeft: "Unten links", bottomRight: "Unten rechts",
        shortcutsTab: "Kürzel", shortcutToggle: "Notch ein- und ausblenden",
        shortcutPress: "Tasten drücken …",
        shortcutNone: "Keins",
        shortcutHint: "Klicke auf ein Feld und drücke deine Tasten. ⌘ oder ⌃ muss dabei sein. Esc bricht ab, ⌫ entfernt das Kürzel.",
        shortcutTaken: "Dieses Kürzel ist schon vergeben. Nimm ein anderes.",
        shortcutRemove: "Kürzel entfernen",
        updateAutomatic: "Automatisch nach Updates suchen",
        updateCheck: "Jetzt suchen",
        updateChecking: "Suche …",
        updateNone: "Version %@ ist aktuell.",
        updateFailed: "Suche fehlgeschlagen. Bist du online?",
        updateAvailable: "Version %@ ist da",
        updateDownload: "Herunterladen",
        whatsNewTitle: "Neu in Version %@",
        whatsNewMissing: "Die Details findest du auf GitHub.",
        whatsNewLater: "Später",
        askUpdateTitle: "Automatisch nach Updates suchen?",
        askUpdateText: "Pro Notch fragt dann einmal am Tag bei GitHub nach, ob es eine neue Version gibt. Installiert wird nie etwas von selbst.",
        askUpdateYes: "Automatisch suchen",
        islandMusic: "Musik in der Island",
        islandMusicHint: "Die zeigt macOS an, nicht Pro Notch. Zum Ausschalten bei „Live-Aktivitäten“ die App ausschalten, zum Beispiel Spotify.",
        openSettings: "Systemeinstellungen öffnen",
        settings: "Einstellungen", language: "Sprache",
        restartHint: "Die Menüleiste wechselt beim nächsten Öffnen der App.",
        languagesTab: "Sprachen", personalizationTab: "Personalisierung", accentColor: "Akzentfarbe",
        generalTab: "Allgemein",
        openAtLogin: "Beim Anmelden öffnen",
        loginNeedsApproval: "macOS braucht noch deine Erlaubnis. Schalte Pro Notch unter „Anmeldeobjekte“ ein.",
        loginFailed: "Das hat nicht geklappt. Bewege Pro Notch in den Ordner „Programme“ und versuche es noch mal, oder füge es unter „Anmeldeobjekte“ selbst hinzu.",
        askLoginTitle: "Pro Notch beim Anmelden öffnen?",
        askLoginText: "Dann ist die Notch nach jedem Neustart wieder da. Du kannst das jederzeit in den Einstellungen ändern.",
        askLoginYes: "Beim Anmelden öffnen",
        askLoginNo: "Nicht jetzt",
        menuBarIcon: "Symbol in der Menüleiste statt im Dock",
        menuBarIconHint: "Verdeckt die Notch das Symbol, mach sie schmaler oder öffne Pro Notch über „Programme“.",
        openApp: "Pro Notch öffnen",
        quit: "Pro Notch beenden",
        animations: "Animationen",
        pointerAnimation: "Auf die Maus reagieren",
        strength: "Stärke",
        reset: "Zurücksetzen",
        resetQuestion: "Notch zurücksetzen?",
        resetDetails: "Größe, Rundung, Animationsdauer und Mausreaktion bekommen wieder die Standardwerte.",
        cancel: "Abbrechen",
        colorNames: ["System", "Blau", "Lila", "Pink", "Rot", "Orange", "Gelb", "Grün", "Graphit"])

    static let french = Strings(
        animationDuration: "Durée d’animation", height: "Hauteur", width: "Largeur",
        rounding: "Arrondi", individual: "individuel",
        matchMenuBar: "Adapter à la barre des menus (bêta)",
        maxWidth: "Largeur maximale",
        accessHint: "Pour ne pas couvrir les menus et les icônes, Pro Notch a besoin de l’autorisation « Accessibilité ». Seules leurs positions sont lues.",
        allowAccess: "Autoriser…",
        guideTitle: "Autoriser l’accessibilité",
        guideStep1: "Ouvrez « Accessibilité » dans les Réglages Système.",
        guideStep2: "Si un ancien Pro Notch figure dans la liste, sélectionnez-le et supprimez-le avec « – ».",
        guideStep3: "Faites glisser cette icône dans la liste et activez-la.",
        guideWaiting: "En attente de l’autorisation…",
        guideDone: "C’est fait ! Tout est prêt.",
        guideClose: "Fermer",
        noCutout: "Aucun écran avec Dynamic Island trouvé.",
        adjustCorners: "Régler chaque coin",
        topLeft: "En haut à gauche", topRight: "En haut à droite",
        bottomLeft: "En bas à gauche", bottomRight: "En bas à droite",
        shortcutsTab: "Raccourcis", shortcutToggle: "Afficher ou masquer l’encoche",
        shortcutPress: "Appuyez…",
        shortcutNone: "Aucun",
        shortcutHint: "Cliquez sur un champ et appuyez sur vos touches, avec ⌘ ou ⌃. Esc annule, ⌫ supprime le raccourci.",
        shortcutTaken: "Ce raccourci est déjà utilisé. Essayez-en un autre.",
        shortcutRemove: "Supprimer le raccourci",
        updateAutomatic: "Rechercher les mises à jour automatiquement",
        updateCheck: "Rechercher",
        updateChecking: "Recherche…",
        updateNone: "La version %@ est à jour.",
        updateFailed: "Échec de la recherche. Êtes-vous en ligne ?",
        updateAvailable: "La version %@ est disponible",
        updateDownload: "Télécharger",
        whatsNewTitle: "Nouveautés de la version %@",
        whatsNewMissing: "Les détails se trouvent sur GitHub.",
        whatsNewLater: "Plus tard",
        askUpdateTitle: "Rechercher les mises à jour automatiquement ?",
        askUpdateText: "Pro Notch demande alors une fois par jour à GitHub s’il existe une nouvelle version. Rien n’est jamais installé automatiquement.",
        askUpdateYes: "Rechercher automatiquement",
        islandMusic: "Musique dans l’île",
        islandMusicHint: "C’est macOS qui l’affiche, pas Pro Notch. Pour la masquer, désactivez l’app sous « Activités en direct », par exemple Spotify.",
        openSettings: "Ouvrir les Réglages Système",
        settings: "Réglages", language: "Langue",
        restartHint: "La barre des menus changera à la prochaine ouverture de l’app.",
        languagesTab: "Langues", personalizationTab: "Personnalisation", accentColor: "Couleur d’accentuation",
        generalTab: "Général",
        openAtLogin: "Ouvrir à la connexion",
        loginNeedsApproval: "macOS a encore besoin de votre autorisation. Activez Pro Notch dans « Ouverture ».",
        loginFailed: "Cela n’a pas fonctionné. Placez Pro Notch dans Applications et réessayez, ou ajoutez-la vous-même dans « Ouverture ».",
        askLoginTitle: "Ouvrir Pro Notch à la connexion ?",
        askLoginText: "L’encoche sera ainsi de retour après chaque redémarrage. Vous pouvez changer cela à tout moment dans les réglages.",
        askLoginYes: "Ouvrir à la connexion",
        askLoginNo: "Pas maintenant",
        menuBarIcon: "Icône dans la barre des menus, pas dans le Dock",
        menuBarIconHint: "Si l’encoche cache l’icône, réduisez sa largeur ou ouvrez Pro Notch depuis Applications.",
        openApp: "Ouvrir Pro Notch",
        quit: "Quitter Pro Notch",
        animations: "Animations",
        pointerAnimation: "Réagir au pointeur",
        strength: "Intensité",
        reset: "Réinitialiser",
        resetQuestion: "Réinitialiser l’encoche ?",
        resetDetails: "La taille, l’arrondi, la durée d’animation et la réaction au pointeur reprennent leurs valeurs par défaut.",
        cancel: "Annuler",
        colorNames: ["Système", "Bleu", "Violet", "Rose", "Rouge", "Orange", "Jaune", "Vert", "Graphite"])

    static let italian = Strings(
        animationDuration: "Durata animazione", height: "Altezza", width: "Larghezza",
        rounding: "Arrotondamento", individual: "singoli",
        matchMenuBar: "Adatta alla barra dei menu (beta)",
        maxWidth: "Larghezza massima",
        accessHint: "Per non coprire menu e icone, Pro Notch ha bisogno del permesso “Accessibilità”. Legge solo le loro posizioni.",
        allowAccess: "Consenti…",
        guideTitle: "Consenti Accessibilità",
        guideStep1: "Apri “Accessibilità” in Impostazioni di Sistema.",
        guideStep2: "Se nell’elenco c’è già un vecchio Pro Notch, selezionalo e rimuovilo con “–”.",
        guideStep3: "Trascina questa icona nell’elenco e attivala.",
        guideWaiting: "In attesa del permesso…",
        guideDone: "Fatto! È tutto pronto.",
        guideClose: "Chiudi",
        noCutout: "Nessuno schermo con Dynamic Island trovato.",
        adjustCorners: "Regola ogni angolo",
        topLeft: "In alto a sinistra", topRight: "In alto a destra",
        bottomLeft: "In basso a sinistra", bottomRight: "In basso a destra",
        shortcutsTab: "Scorciatoie", shortcutToggle: "Mostra o nascondi il notch",
        shortcutPress: "Premi i tasti…",
        shortcutNone: "Nessuna",
        shortcutHint: "Fai clic su un campo e premi i tasti, con ⌘ o ⌃. Esc annulla, ⌫ rimuove la scorciatoia.",
        shortcutTaken: "Questa scorciatoia è già in uso. Provane un’altra.",
        shortcutRemove: "Rimuovi scorciatoia",
        updateAutomatic: "Cerca aggiornamenti automaticamente",
        updateCheck: "Cerca ora",
        updateChecking: "Ricerca…",
        updateNone: "La versione %@ è aggiornata.",
        updateFailed: "Ricerca non riuscita. Sei online?",
        updateAvailable: "È disponibile la versione %@",
        updateDownload: "Scarica",
        whatsNewTitle: "Novità della versione %@",
        whatsNewMissing: "I dettagli si trovano su GitHub.",
        whatsNewLater: "Più tardi",
        askUpdateTitle: "Cercare aggiornamenti automaticamente?",
        askUpdateText: "Pro Notch chiede una volta al giorno a GitHub se c’è una nuova versione. Non installa mai nulla da solo.",
        askUpdateYes: "Cerca automaticamente",
        islandMusic: "Musica nell’isola",
        islandMusicHint: "La mostra macOS, non Pro Notch. Per nasconderla, disattiva l’app in “Attività in tempo reale”, per esempio Spotify.",
        openSettings: "Apri Impostazioni di Sistema",
        settings: "Impostazioni", language: "Lingua",
        restartHint: "La barra dei menu cambierà alla prossima apertura dell’app.",
        languagesTab: "Lingue", personalizationTab: "Personalizzazione", accentColor: "Colore di risalto",
        generalTab: "Generali",
        openAtLogin: "Apri al login",
        loginNeedsApproval: "macOS ha ancora bisogno del tuo permesso. Attiva Pro Notch in “Elementi login”.",
        loginFailed: "Non ha funzionato. Sposta Pro Notch in Applicazioni e riprova, oppure aggiungila tu in “Elementi login”.",
        askLoginTitle: "Aprire Pro Notch al login?",
        askLoginText: "Così il notch torna dopo ogni riavvio. Puoi cambiarlo in qualsiasi momento nelle impostazioni.",
        askLoginYes: "Apri al login",
        askLoginNo: "Non ora",
        menuBarIcon: "Icona nella barra dei menu invece che nel Dock",
        menuBarIconHint: "Se il notch copre l’icona, rendilo più stretto o apri Pro Notch da Applicazioni.",
        openApp: "Apri Pro Notch",
        quit: "Esci da Pro Notch",
        animations: "Animazioni",
        pointerAnimation: "Reagisci al puntatore",
        strength: "Intensità",
        reset: "Ripristina",
        resetQuestion: "Ripristinare il notch?",
        resetDetails: "Dimensioni, arrotondamento, durata dell’animazione e reazione al puntatore tornano ai valori predefiniti.",
        cancel: "Annulla",
        colorNames: ["Sistema", "Blu", "Viola", "Rosa", "Rosso", "Arancione", "Giallo", "Verde", "Grafite"])

    static let spanish = Strings(
        animationDuration: "Duración de animación", height: "Altura", width: "Anchura",
        rounding: "Redondeo", individual: "individual",
        matchMenuBar: "Ajustar a la barra de menús (beta)",
        maxWidth: "Anchura máxima",
        accessHint: "Para no tapar menús ni iconos, Pro Notch necesita el permiso «Accesibilidad». Solo lee sus posiciones.",
        allowAccess: "Permitir…",
        guideTitle: "Permitir Accesibilidad",
        guideStep1: "Abre «Accesibilidad» en Ajustes del Sistema.",
        guideStep2: "Si ya hay un Pro Notch antiguo en la lista, selecciónalo y quítalo con «–».",
        guideStep3: "Arrastra este icono a la lista y actívalo.",
        guideWaiting: "Esperando el permiso…",
        guideDone: "¡Listo! Ya está todo.",
        guideClose: "Cerrar",
        noCutout: "No se ha encontrado ninguna pantalla con Dynamic Island.",
        adjustCorners: "Ajustar cada esquina",
        topLeft: "Arriba a la izquierda", topRight: "Arriba a la derecha",
        bottomLeft: "Abajo a la izquierda", bottomRight: "Abajo a la derecha",
        shortcutsTab: "Atajos", shortcutToggle: "Mostrar u ocultar el notch",
        shortcutPress: "Pulsa teclas…",
        shortcutNone: "Ninguno",
        shortcutHint: "Haz clic en un campo y pulsa las teclas, con ⌘ o ⌃. Esc cancela, ⌫ elimina el atajo.",
        shortcutTaken: "Este atajo ya está en uso. Prueba con otro.",
        shortcutRemove: "Eliminar atajo",
        updateAutomatic: "Buscar actualizaciones automáticamente",
        updateCheck: "Buscar ahora",
        updateChecking: "Buscando…",
        updateNone: "La versión %@ está al día.",
        updateFailed: "No se pudo buscar. ¿Tienes conexión?",
        updateAvailable: "Ya está la versión %@",
        updateDownload: "Descargar",
        whatsNewTitle: "Novedades de la versión %@",
        whatsNewMissing: "Los detalles están en GitHub.",
        whatsNewLater: "Más tarde",
        askUpdateTitle: "¿Buscar actualizaciones automáticamente?",
        askUpdateText: "Pro Notch pregunta una vez al día a GitHub si hay una versión nueva. Nunca instala nada por sí solo.",
        askUpdateYes: "Buscar automáticamente",
        islandMusic: "Música en la isla",
        islandMusicHint: "La muestra macOS, no Pro Notch. Para ocultarla, desactiva la app en «Actividades en directo», por ejemplo Spotify.",
        openSettings: "Abrir Ajustes del Sistema",
        settings: "Ajustes", language: "Idioma",
        restartHint: "La barra de menús cambiará la próxima vez que abras la app.",
        languagesTab: "Idiomas", personalizationTab: "Personalización", accentColor: "Color de realce",
        generalTab: "General",
        openAtLogin: "Abrir al iniciar sesión",
        loginNeedsApproval: "macOS aún necesita tu permiso. Activa Pro Notch en «Ítems de inicio».",
        loginFailed: "No ha funcionado. Mueve Pro Notch a Aplicaciones e inténtalo de nuevo, o añádela tú en «Ítems de inicio».",
        askLoginTitle: "¿Abrir Pro Notch al iniciar sesión?",
        askLoginText: "Así el notch vuelve después de cada reinicio. Puedes cambiarlo en cualquier momento en los ajustes.",
        askLoginYes: "Abrir al iniciar sesión",
        askLoginNo: "Ahora no",
        menuBarIcon: "Icono en la barra de menús en vez del Dock",
        menuBarIconHint: "Si el notch tapa el icono, hazlo más estrecho o abre Pro Notch desde Aplicaciones.",
        openApp: "Abrir Pro Notch",
        quit: "Salir de Pro Notch",
        animations: "Animaciones",
        pointerAnimation: "Reaccionar al puntero",
        strength: "Intensidad",
        reset: "Restablecer",
        resetQuestion: "¿Restablecer el notch?",
        resetDetails: "El tamaño, el redondeo, la duración de la animación y la reacción al puntero vuelven a sus valores predeterminados.",
        cancel: "Cancelar",
        colorNames: ["Sistema", "Azul", "Morado", "Rosa", "Rojo", "Naranja", "Amarillo", "Verde", "Grafito"])

    // Systembegriffe („Эфир активности“, „Объекты входа“ …) wie in macOS.
    static let russian = Strings(
        animationDuration: "Длительность", height: "Высота", width: "Ширина",
        rounding: "Скругление", individual: "отдельно",
        matchMenuBar: "Подстроить под строку меню (бета)",
        maxWidth: "Максимальная ширина",
        accessHint: "Чтобы не закрывать меню и значки, Pro Notch нужно разрешение «Универсальный доступ». Считывается только их расположение.",
        allowAccess: "Разрешить…",
        guideTitle: "Разрешить универсальный доступ",
        guideStep1: "Откройте «Универсальный доступ» в Системных настройках.",
        guideStep2: "Если в списке уже есть старый Pro Notch, выберите его и удалите кнопкой «–».",
        guideStep3: "Перетащите этот значок в список и включите его.",
        guideWaiting: "Ожидание разрешения…",
        guideDone: "Готово! Всё настроено.",
        guideClose: "Закрыть",
        noCutout: "Дисплей с Dynamic Island не найден.",
        adjustCorners: "Настроить каждый угол",
        topLeft: "Вверху слева", topRight: "Вверху справа", bottomLeft: "Внизу слева", bottomRight: "Внизу справа",
        shortcutsTab: "Клавиши", shortcutToggle: "Показать или скрыть чёлку",
        shortcutPress: "Нажмите…",
        shortcutNone: "Нет",
        shortcutHint: "Щёлкните поле и нажмите клавиши вместе с ⌘ или ⌃. Esc отменяет, ⌫ удаляет сочетание.",
        shortcutTaken: "Это сочетание уже занято. Выберите другое.",
        shortcutRemove: "Удалить сочетание",
        updateAutomatic: "Проверять обновления автоматически",
        updateCheck: "Проверить",
        updateChecking: "Проверка…",
        updateNone: "Версия %@ — последняя.",
        updateFailed: "Не удалось проверить. Есть ли интернет?",
        updateAvailable: "Доступна версия %@",
        updateDownload: "Скачать",
        whatsNewTitle: "Новое в версии %@",
        whatsNewMissing: "Подробности есть на GitHub.",
        whatsNewLater: "Позже",
        askUpdateTitle: "Проверять обновления автоматически?",
        askUpdateText: "Pro Notch будет раз в день спрашивать у GitHub, есть ли новая версия. Само ничего не устанавливается.",
        askUpdateYes: "Проверять автоматически",
        islandMusic: "Музыка на острове",
        islandMusicHint: "Её показывает macOS, а не Pro Notch. Чтобы убрать её, выключите приложение в разделе «Эфир активности», например Spotify.",
        openSettings: "Открыть Системные настройки",
        settings: "Настройки", language: "Язык",
        restartHint: "Строка меню изменится при следующем открытии приложения.",
        languagesTab: "Языки", personalizationTab: "Персонализация", accentColor: "Цветовой акцент",
        generalTab: "Основные",
        openAtLogin: "Открывать при входе",
        loginNeedsApproval: "macOS ещё нужно ваше разрешение. Включите Pro Notch в разделе «Объекты входа».",
        loginFailed: "Не получилось. Переместите Pro Notch в папку «Программы» и попробуйте ещё раз или добавьте его сами в разделе «Объекты входа».",
        askLoginTitle: "Открывать Pro Notch при входе?",
        askLoginText: "Тогда чёлка будет появляться после каждой перезагрузки. Это можно изменить в настройках в любое время.",
        askLoginYes: "Открывать при входе",
        askLoginNo: "Не сейчас",
        menuBarIcon: "Значок в строке меню вместо Dock",
        menuBarIconHint: "Если чёлка закрывает значок, сделайте её уже или откройте Pro Notch из папки «Программы».",
        openApp: "Открыть Pro Notch",
        quit: "Завершить Pro Notch",
        animations: "Анимация",
        pointerAnimation: "Реагировать на указатель",
        strength: "Сила",
        reset: "Сбросить",
        resetQuestion: "Сбросить настройки чёлки?",
        resetDetails: "Размер, скругление, длительность анимации и реакция на указатель вернутся к значениям по умолчанию.",
        cancel: "Отменить",
        colorNames: ["Системный", "Синий", "Фиолетовый", "Розовый", "Красный", "Оранжевый", "Жёлтый", "Зелёный", "Графит"])
}
