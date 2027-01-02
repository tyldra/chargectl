import AppKit

/// The language Chargectl is shown in: the Mac's, or one chosen in Settings. The choice is stored where
/// System Settings keeps an app's language, so both always show the same one. It applies from the next start.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case japanese = "ja"
    case korean = "ko"
    case german = "de"
    case french = "fr"
    case spanish = "es"
    case brazilianPortuguese = "pt-BR"

    var id: Self { self }

    /// Its own name, so anyone can find their language whatever Chargectl is set to.
    var name: String {
        switch self {
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        case .traditionalChinese: "繁體中文"
        case .japanese: "日本語"
        case .korean: "한국어"
        case .german: "Deutsch"
        case .french: "Français"
        case .spanish: "Español"
        case .brazilianPortuguese: "Português (Brasil)"
        }
    }

    /// The language on screen now.
    static var current: AppLanguage { Bundle.main.preferredLocalizations.first.flatMap(AppLanguage.init) ?? .english }

    /// The chosen language; nil follows the Mac.
    static var chosen: AppLanguage? {
        get { languages(in: Bundle.main.bundleIdentifier ?? DaemonIdentity.appIdentifier).map(best) }
        set {
            if let newValue {
                UserDefaults.standard.set([newValue.rawValue], forKey: LanguageOverride.key)
            } else {
                UserDefaults.standard.removeObject(forKey: LanguageOverride.key)
            }
        }
    }

    /// The language the next start will use.
    static var next: AppLanguage { chosen ?? best(languages(in: UserDefaults.globalDomain) ?? []) }

    private static func languages(in domain: String) -> [String]? {
        UserDefaults.standard.persistentDomain(forName: domain)?[LanguageOverride.key] as? [String]
    }

    private static func best(_ preferred: [String]) -> AppLanguage {
        Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferred).first
            .flatMap(AppLanguage.init) ?? .english
    }

    /// Starts Chargectl again with the dashboard open. Exiting this way leaves the helper running, so
    /// the charge stays under control meanwhile.
    static func restart() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments =
            [
                "-c", "app=$1 page=$2; shift 2; sleep 1; exec /usr/bin/open -n -a \"$app\" \"$page\" --args \"$@\"",
                "sh",
                Bundle.main.bundleURL.path, WindowID.dashboardURL.absoluteString,
            ] + CommandLine.arguments.dropFirst()
        do { try process.run() } catch { return }
        exit(0)
    }
}
