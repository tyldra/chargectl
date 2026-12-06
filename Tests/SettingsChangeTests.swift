import Foundation
import Testing

/// A settings change made from settings another client has changed since is made again on the
/// helper's settings, so neither change is lost.
@Suite struct SettingsChangeTests {
    /// Answers like a helper that checks the settings a change was made from.
    private final class Helper {
        var settings: ChargeSettings
        var sent: [ChargeSettings] = []
        /// Settings another client sets just before each of the next answers.
        var interruptions: [ChargeSettings] = []

        init(_ settings: ChargeSettings) {
            self.settings = settings
        }

        func receive(_ new: ChargeSettings, expected: ChargeSettings) -> SettingsChangeResult {
            sent.append(new)
            if !interruptions.isEmpty { settings = interruptions.removeFirst() }
            guard expected == settings else { return .conflict(settings) }
            settings = new
            return .applied(new)
        }
    }

    @Test func appliesAChangeToUnchangedSettings() async throws {
        let helper = Helper(.limit(80, sailing: 5))
        let result = try await SettingsChange.apply(
            { $0.limit = 70 }, from: helper.settings,
            send: { helper.receive($0, expected: $1) })
        #expect(result.limit == 70)
        #expect(helper.sent.count == 1)
    }

    @Test func keepsAChangeAnotherClientMadeMeanwhile() async throws {
        let helper = Helper(.limit(80, sailing: 5))
        let seen = helper.settings
        // The dashboard sets 70% after Shortcuts read the settings.
        helper.settings.limit = 70
        let result = try await SettingsChange.apply(
            { $0.isEnabled = false }, from: seen,
            send: { helper.receive($0, expected: $1) })
        #expect(result.limit == 70)
        #expect(result.isEnabled == false)
        #expect(helper.settings == result)
        #expect(helper.sent.count == 2)
    }

    @Test func sendsNothingWhenTheHelperAlreadyHasTheChange() async throws {
        let helper = Helper(.limit(80, sailing: 5))
        let seen = helper.settings
        helper.settings.limit = 70
        let result = try await SettingsChange.apply(
            { $0.limit = 70 }, from: seen,
            send: { helper.receive($0, expected: $1) })
        #expect(result.limit == 70)
        #expect(helper.sent.count == 1)
    }

    @Test func givesUpWhenTheSettingsKeepChanging() async {
        let helper = Helper(.limit(80, sailing: 5))
        helper.interruptions = (0..<SettingsChange.attempts).map { .limit(60 + $0, sailing: 5) }
        await #expect(throws: SettingsChangeError.keptChanging) {
            try await SettingsChange.apply(
                { $0.isEnabled = false }, from: helper.settings,
                send: { helper.receive($0, expected: $1) })
        }
        #expect(helper.sent.count == SettingsChange.attempts)
    }

    @Test func passesOnARefusal() async {
        await #expect(throws: SettingsChangeError.rejected("no")) {
            try await SettingsChange.apply(
                { $0.limit = 70 }, from: .limit(80, sailing: 5),
                send: { _, _ in .rejected("no") })
        }
    }

    @Test func onlyNewHelpersCheckTheSettings() {
        #expect(DaemonIdentity.checksSettings(DaemonIdentity.settingsCheckSince))
        #expect(DaemonIdentity.checksSettings("1.0.0"))
        #expect(DaemonIdentity.checksSettings("0.3.12") == false)
        #expect(DaemonIdentity.checksSettings("unknown") == false)
    }
}
