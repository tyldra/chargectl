import Foundation

/// A time of day split into its digits and its AM or PM, so large times can draw the period small.
nonisolated struct TimeParts {
    var digits = ""
    /// Empty on a 24-hour clock.
    var period = ""
    /// Whether the language writes the period before the digits, as in 上午8:00.
    var periodFirst = false

    init(_ date: Date, locale: Locale = .current) {
        let text = date.formatted(.dateTime.hour().minute().locale(locale).attributedStyle)
        for run in text.runs {
            let part = String(text[run.range].characters)
            if run.dateField == .amPM {
                period = part
                periodFirst = digits.isEmpty
            } else {
                digits += part
            }
        }
        digits = digits.trimmingCharacters(in: .whitespaces)
    }
}
