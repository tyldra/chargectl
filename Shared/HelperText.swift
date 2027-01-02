import Foundation

/// The helper writes its log and its errors in English. This finds the line it wrote among the ones
/// below and returns it in the app's language; a line it doesn't know stays in English.
///
/// Each entry is also its key in Localizable.xcstrings. After changing a line in the helper, change it
/// here and in the catalog.
nonisolated enum HelperText {
    typealias Translate = @Sendable (String) -> String

    /// The first match wins, so a longer line stands before a shorter one that would also fit it.
    static let lines = [
        "wall power reconnected: the battery cannot be read",
        "wall power reconnected",
        "wall power cut; the battery runs the Mac",
        "charger plugged in",
        "charger unplugged",
        "on battery, no charger",
        "macOS charge limit is off",
        "macOS charge limit is %lld%%",
        "battery charging at %@",
        "battery discharging at %@ with the charger plugged in",
        "battery discharging at %@",
        "battery idle; the charger runs the Mac",
        "battery idle",
        "Chargectl is not open; macOS manages charging until it opens",
        "Chargectl quit; macOS manages charging until it opens again",
        "Chargectl opened; charge control resumed",
        "Chargectl was updated; restarting the helper",
        "Chargectl was updated while the helper was stopped; restarting into %@",
        "reopened Chargectl after the update",
        "the app can now start the helper without a password",
        "the helper runs from %@ from the next restart",
        "cutting wall power works again",
        "control service removed; wall power restored",
        "stopped; wall power reconnected",
        "limit changed in System Settings: %lld%% → %lld%%",
        "top up to 100%% started",
        "discharge to %lld%% started",
        "calibration started: draining to %lld%%",
        "top up stopped",
        "discharge stopped",
        "calibration stopped",
        "full charge stopped",
        "full charge for %@ skipped",
        "top up finished at 100%%",
        "discharge finished at %lld%%",
        "full charge time reached at %lld%%",
        "calibration: reached 100%%, resting for an hour",
        "calibration: reached %lld%%, charging to 100%%",
        "calibration finished",
        "automatic calibration started: down to %lld%%, then up to 100%%",
        "sleeping with wall power cut to keep the %lld%% limit",
        "sleeping with wall power cut to keep discharging",
        "limits below 80%% will be held by switching wall power",
        "macOS charge limit is not available; holding the limit by switching wall power",
        "not running as root; wall power cannot be switched",
        "AppleSMC is unavailable; charge control is off",
        "no wall-power key on this Mac; charge control is off",
        "switching wall power with SMC key %@",
        "settings could not be read (%@); starting from the defaults",
        "starting charge control",
        "charge control off",
        "on battery",
        "charging to %lld%%",
        "fully charged",
        "holding at %lld%%, running on the charger",
        "holding at %lld%%",
        "sailing down to %lld%%",
        "above the limit, discharging",
        "above the limit, running on the charger",
        "sailing on the charger, charges again at %lld%%",
        "macOS kept charging past %lld%%; running on battery back to it",
        "discharging to %lld%%",
        "too warm, charging paused",
        "topping up to 100%",
        "charging to 100%% by %@",
        "calibrating, draining to %lld%%",
        "calibrating, charging to 100%",
        "calibrating, resting at 100%",
        "battery read failed: %@",
        "reading the macOS charge limit failed: %@",
        "setting the macOS charge limit to %lld%% failed: %@",
        "restoring the macOS charge limit failed: %@",
        "switching wall power failed: %@",
        "reconnecting wall power failed: %@",
        "setting the MagSafe LED failed: %@",
        "the updated helper was not installed: %@",
        "could not move the helper to %@: %@",
        "could not remove what an older version left: %@",
        "could not write %@: %@",
        "could not delete %@: %@",
        "The settings could not be read: %@",
        "Charge control is off. Turn it on first.",
        "This Mac has no wall-power key, so charging cannot be controlled.",
        "The battery is already at or below %lld%%.",
        "There is no full charge to skip.",
        "The battery has not been read yet. Try again.",
        "Wall power could not be reconnected, so nothing was removed. Try again. If it keeps failing, move Chargectl to the Trash, and the helper removes everything within a few minutes.",
        "this Mac has no battery",
        "the battery registry entry could not be read",
        "Cutting wall power has no effect: the battery keeps charging. A macOS or firmware update may have changed how charging is controlled.",
    ]

    /// One changed setting; the helper joins several with commas after "settings: ".
    static let changes = [
        "charge control %@ → %@",
        "limit %lld%% → %lld%%",
        "sailing %lld%% → %lld%%",
        "automatic discharge %@ → %@",
        "heat protection %@ → %@",
        "heat threshold %lld °C → %lld °C",
        "discharge asleep %@ → %@",
        "MagSafe LED %@ → %@",
        "full by %@ → %@",
        "smart limit %@ → %@",
        "calendar trip at %@",
        "no calendar trip ahead",
        "auto calibration %@ → %@",
    ]

    /// What can stand in for %@ in a changed setting.
    static let values = [
        "on",
        "off",
        "automatic",
        "every %lld months",
        "every day at %@",
        "weekdays at %@",
        "once, %@",
        "%@ at %@",
    ]

    private static let patterns = compile(lines)
    private static let changePatterns = compile(changes)
    private static let valuePatterns = compile(values)
    private static let settingsPrefix = "settings: "

    static func localized(
        _ message: String,
        translate: Translate = { Bundle.main.localizedString(forKey: $0, value: $0, table: nil) }
    ) -> String {
        if message.hasPrefix(settingsPrefix) {
            let changed = split(String(message.dropFirst(settingsPrefix.count)))
                .map { fill($0, from: changePatterns, translate: translate, nested: true) ?? $0 }
            return String(format: translate("settings: %@"), changed.formatted(.list(type: .and, width: .narrow)))
        }
        return fill(message, from: patterns, translate: translate) ?? message
    }

    private struct Pattern: @unchecked Sendable {
        let key: String
        // NSRegularExpression is immutable and documented as safe to use from several threads.
        let expression: NSRegularExpression
        let numbers: [Bool]
    }

    private static func compile(_ keys: [String]) -> [Pattern] {
        keys.compactMap { key in
            var pattern = NSRegularExpression.escapedPattern(for: key.replacingOccurrences(of: "%%", with: "%"))
            let numbers = key.matches(of: /%(@|lld)/).map { $0.output.1 == "lld" }
            pattern = pattern.replacingOccurrences(of: "%lld", with: "(\\d+)").replacingOccurrences(
                of: "%@", with: "(.+?)")
            return (try? NSRegularExpression(pattern: "^\(pattern)$", options: .dotMatchesLineSeparators)).map {
                Pattern(key: key, expression: $0, numbers: numbers)
            }
        }
    }

    private static func fill(
        _ text: String, from patterns: [Pattern], translate: Translate, nested: Bool = false
    ) -> String? {
        let whole = NSRange(text.startIndex..., in: text)
        for pattern in patterns {
            guard let match = pattern.expression.firstMatch(in: text, range: whole) else { continue }
            let translation = translate(pattern.key)
            // A line without values is not a format: its % stands for itself.
            guard !pattern.numbers.isEmpty || pattern.key.contains("%%") else { return translation }
            let arguments = pattern.numbers.enumerated().map { index, isNumber -> any CVarArg in
                let value = Range(match.range(at: index + 1), in: text).map { String(text[$0]) } ?? ""
                if isNumber { return Int(value) ?? 0 }
                return nested ? fill(value, from: valuePatterns, translate: translate) ?? value : value
            }
            return String(format: translation, arguments: arguments)
        }
        return nil
    }

    /// Splits at the commas between settings, not at the ones inside a value such as "Mon, Wed at 9:00".
    private static func split(_ text: String) -> [String] {
        let names = changes.map { String($0.prefix { $0 != "%" }) }
        return text.components(separatedBy: ", ").reduce(into: [String]()) { parts, piece in
            if parts.isEmpty || names.contains(where: piece.hasPrefix) {
                parts.append(piece)
            } else {
                parts[parts.count - 1] += ", " + piece
            }
        }
    }
}
