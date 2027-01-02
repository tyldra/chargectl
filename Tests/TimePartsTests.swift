import Foundation
import Testing

@Suite struct TimePartsTests {
    private var morning: Date { Calendar.current.date(bySettingHour: 8, minute: 5, second: 0, of: .now)! }

    @Test func periodFollowsTheDigitsInEnglish() {
        let time = TimeParts(morning, locale: Locale(identifier: "en_US"))
        #expect(time.digits == "8:05")
        #expect(time.period == "AM")
        #expect(!time.periodFirst)
    }

    @Test(arguments: ["zh_TW", "ko_KR"]) func periodComesFirst(locale: String) {
        let time = TimeParts(morning, locale: Locale(identifier: locale))
        #expect(time.digits == "8:05")
        #expect(!time.period.isEmpty)
        #expect(time.periodFirst)
    }

    @Test func noPeriodOnA24HourClock() {
        let time = TimeParts(morning, locale: Locale(identifier: "de_DE"))
        #expect(time.digits == "08:05")
        #expect(time.period.isEmpty)
    }
}
