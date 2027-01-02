import Foundation
import Testing

/// The helper's English lines, shown in the app's language.
@Suite struct HelperTextTests {
    /// Marks what was looked up, so a line that is not recognized stands out.
    private func shown(_ message: String) -> String { HelperText.localized(message) { "[\($0)]" } }

    @Test func everyStatusIsRecognized() {
        let noon = Date(timeIntervalSince1970: 43_200)
        let activities: [ChargeActivity] = [
            .starting, .off, .onBattery, .charging(to: 80), .full, .sailing(limit: 80, lowerBound: 75),
            .sailing(limit: 80, lowerBound: 80), .aboveLimit(80), .holdingAbove(90), .holding(80),
            .sailingHold(78, resumeAt: 75), .stoppedOvercharge(80), .discharging(to: 50), .heatPaused, .toppingUp,
            .chargingFull(by: noon), .calibrating(.draining), .calibrating(.charging), .calibrating(.holding),
        ]
        for activity in activities {
            #expect(shown(activity.summary).hasPrefix("["), "not recognized: \(activity.summary)")
        }
        for mode in [ChargeMode.topUp, .discharge(to: 50), .calibrate(.draining, since: noon), .fullBy(noon)] {
            #expect(shown("\(mode.title) stopped").hasPrefix("["), "not recognized: \(mode.title) stopped")
        }
    }

    @Test func hardwareChangesAreRecognized() {
        var observer = PowerObserver()
        var lines = observer.changes(
            ObservedPower(percent: 50, chargerAttached: true, wallPowerConnected: true, current: 2, macOSLimit: 80))
        for _ in 0..<2 {
            lines += observer.changes(
                ObservedPower(percent: 50, chargerAttached: true, wallPowerConnected: false, current: -1))
        }
        for _ in 0..<2 {
            lines += observer.changes(
                ObservedPower(percent: 50, chargerAttached: false, wallPowerConnected: true, current: 0))
        }
        #expect(lines.count >= 8)
        for line in lines { #expect(shown(line).hasPrefix("["), "not recognized: \(line)") }
    }

    @Test func everyChangedSettingIsRecognized() {
        var new = ChargeSettings()
        let old = new
        new.isEnabled.toggle()
        new.limit -= 10
        new.sailing += 3
        new.autoDischarge.toggle()
        new.heatProtection.toggle()
        new.heatThreshold += 2
        new.holdAsleep.toggle()
        new.fullBy = FullBySchedule(hour: 9, minute: 0, weekdays: [2, 4])
        new.smartLimit.toggle()
        new.tripUntil = Date(timeIntervalSince1970: 43_200)
        new.calibrateEveryMonths = 2
        let changes = new.changes(from: old)
        #expect(changes.count == 11)
        let text = HelperText.localized("settings: " + changes.joined(separator: ", ")) {
            $0 == "settings: %@" ? $0 : "[\($0)]"
        }
        // One bracket for each setting, more for the values inside: nothing was left out or split.
        #expect(text.components(separatedBy: "full by").count == 2)
        for change in changes {
            let whole = HelperText.localized("settings: " + change) { $0 == "settings: %@" ? $0 : "[\($0)]" }
            #expect(whole.hasPrefix("settings: [") && whole.hasSuffix("]"), "not recognized: \(change)")
        }
    }

    @Test func valuesKeepTheirPlaceWhenTheOrderChanges() {
        let text = HelperText.localized("setting the macOS charge limit to 80% failed: timed out") { _ in
            "%2$@ (%1$lld%%)"
        }
        #expect(text == "timed out (80%)")
    }

    @Test func percentSignsSurvive() {
        #expect(HelperText.localized("topping up to 100%") { $0 } == "topping up to 100%")
        #expect(HelperText.localized("top up to 100% started") { $0 } == "top up to 100% started")
        #expect(
            HelperText.localized("limit changed in System Settings: 80% → 90%") { $0 }
                == "limit changed in System Settings: 80% → 90%")
    }

    @Test func unknownLinesStayAsTheyAre() {
        #expect(shown("something new at 50% %@") == "something new at 50% %@")
    }
}
