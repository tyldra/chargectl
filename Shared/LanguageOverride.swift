import Foundation

/// Sets the language of this process only. Call it first thing: text loaded earlier keeps its language.
nonisolated enum LanguageOverride {
    /// The key macOS reads an app's languages from; System Settings writes the same one.
    static let key = "AppleLanguages"

    static func use(_ languages: [String]) {
        let defaults = UserDefaults.standard
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments[key] = languages
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }
}
