import Foundation

/// The helper's answer to a settings change sent with the settings it was made from
/// (ChargeDaemonProtocol.updateSettings(_:ifUnchangedFrom:reply:)).
nonisolated enum SettingsChangeResult: Codable, Equatable, Sendable {
    /// The helper took the change and now has these settings.
    case applied(ChargeSettings)
    /// The helper's settings changed after the client read them; these are its settings now.
    case conflict(ChargeSettings)
    /// The helper could not use the change; the message is for the user.
    case rejected(String)
}

nonisolated enum SettingsChangeError: LocalizedError, Equatable {
    case rejected(String)
    /// Another client kept changing the settings while this change was being made.
    case keptChanging

    var errorDescription: String? {
        switch self {
        case .rejected(let message): HelperText.localized(message)
        case .keptChanging: String(localized: "The settings kept changing while this change was being made. Try again.")
        }
    }
}

/// Changes the helper's settings without undoing a change another client made at the same time,
/// such as Shortcuts while the dashboard is open. The change is a function of the settings: it is
/// sent with the settings it was made from, and made again on the helper's newer settings when
/// they differ.
nonisolated enum SettingsChange {
    /// How many times a change is made again on newer settings before giving up.
    static let attempts = 3

    /// Makes `change` on `current`, the helper's settings as last read, and returns the helper's
    /// settings afterwards. `send` delivers the new settings with the ones they were made from.
    static func apply(
        _ change: (inout ChargeSettings) -> Void, from current: ChargeSettings,
        send: (_ settings: ChargeSettings, _ expected: ChargeSettings) async throws -> SettingsChangeResult
    ) async throws -> ChargeSettings {
        var current = current
        for _ in 0..<attempts {
            var settings = current
            change(&settings)
            settings = settings.normalized()
            if settings == current { return current }
            switch try await send(settings, current) {
            case .applied(let applied): return applied
            case .conflict(let latest): current = latest
            case .rejected(let message): throw SettingsChangeError.rejected(message)
            }
        }
        throw SettingsChangeError.keptChanging
    }
}
