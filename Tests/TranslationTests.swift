import Foundation
import Testing

/// The String Catalogs are complete, and no translation loses a value the app fills in.
@Suite struct TranslationTests {
    static let languages = ["zh-Hans", "zh-Hant", "ja", "ko", "de", "fr", "es", "pt-BR"]
    static let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("App/Resources")

    private struct Catalog: Decodable {
        struct Entry: Decodable {
            var shouldTranslate: Bool?
            var localizations: [String: Localization]?
        }
        struct Localization: Decodable {
            struct Unit: Decodable {
                var state: String
                var value: String
            }
            struct Form: Decodable { var stringUnit: Unit }
            struct Variations: Decodable { var plural: [String: Form]? }
            /// Several ways to say one phrase to Siri.
            struct Phrases: Decodable {
                var state: String
                var values: [String]
            }
            var stringUnit: Unit?
            var stringSet: Phrases?
            var variations: Variations?

            var forms: [String: Unit] {
                if let stringUnit { return ["": stringUnit] }
                if let stringSet, let first = stringSet.values.first {
                    return ["": Unit(state: stringSet.state, value: first)]
                }
                return variations?.plural?.mapValues(\.stringUnit) ?? [:]
            }
        }
        var strings: [String: Entry]
    }

    private static func catalog(_ name: String) throws -> Catalog {
        try JSONDecoder().decode(
            Catalog.self, from: Data(contentsOf: resources.appendingPathComponent("\(name).xcstrings")))
    }

    /// The values a text takes, in the order of the English one.
    private static func values(_ text: String) -> [String] {
        text.matches(of: /%(?:(\d)\$)?(@|lld)/).enumerated().map { index, match in
            (Int(match.output.1 ?? "") ?? index + 1, String(match.output.2))
        }
        .sorted { $0.0 < $1.0 }.map { "\($0.0)\($0.1)" }
    }

    @Test(arguments: ["Localizable", "InfoPlist", "AppShortcuts"])
    func everyTextIsTranslated(_ name: String) throws {
        for (key, entry) in try Self.catalog(name).strings where entry.shouldTranslate != false {
            let english =
                entry.localizations?["en"]?.forms["other"]?.value
                ?? entry.localizations?["en"]?.forms[""]?.value ?? key
            for language in Self.languages {
                let forms = entry.localizations?[language]?.forms ?? [:]
                #expect(!forms.isEmpty, "\(language) is missing: \(key)")
                for (form, unit) in forms {
                    #expect(unit.state == "translated", "\(language) is not finished: \(key)")
                    // "One entry" may leave its number out.
                    guard form != "one" else { continue }
                    #expect(Self.values(unit.value) == Self.values(english), "\(language) values differ: \(key)")
                    #expect(
                        unit.value.contains("${applicationName}") == english.contains("${applicationName}"),
                        "\(language) loses the app's name: \(key)")
                }
            }
        }
    }

    @Test func everyHelperLineIsInTheCatalog() throws {
        let keys = try Self.catalog("Localizable").strings
        for line in HelperText.lines + HelperText.changes + HelperText.values + ["settings: %@"] {
            #expect(keys[line] != nil, "not in Localizable.xcstrings: \(line)")
        }
    }

    /// What the helper answers when it turns a job down is shown to people, so the app must know it.
    @Test func everyRefusalOfTheHelperIsKnown() throws {
        let source = try String(
            contentsOf: Self.resources.appendingPathComponent("../../Daemon/ChargeController.swift"), encoding: .utf8)
        let refusals = source.matches(of: /return "([A-Z](?:\\\([^)]*\)|[^"\\])*\.)"/).map {
            String($0.output.1).replacing(/\\\([^)]*\)/, with: "80")
        }
        #expect(refusals.count >= 5)
        for refusal in refusals {
            let shown = HelperText.localized(refusal, translate: { _ in "known" })
            #expect(shown == "known", "not in HelperText: \(refusal)")
        }
    }
}
