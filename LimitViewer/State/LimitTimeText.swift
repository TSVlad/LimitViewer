import Foundation

/// Time texts of the panel. Pure functions, formatted by the system for the current locale.
nonisolated enum LimitTimeText {
    /// The longest span the countdown names. A reset time further away is shown as this far.
    static let longestCountdown: TimeInterval = 100 * 366 * 86_400

    /// Time left until a limit resets: hours and minutes under a day, days and hours from a day up.
    /// For example "2 hr, 15 min" in English and "2 ч 15 мин" in Russian.
    /// `bundle` holds the strings of the interface language; `locale` says how they are written.
    static func countdown(until date: Date, now: Date, bundle: Bundle, locale: Locale) -> String {
        // A span is never longer than the longest one named: the whole hours of a longer one do not fit an `Int`.
        let seconds = min(max(date.timeIntervalSince(now), 0), longestCountdown)
        guard seconds > 0 else { return String(localized: "Reset time passed", bundle: bundle) }

        let style = Date.ComponentsFormatStyle(style: .abbreviated).locale(locale)
        if seconds < 86_400 {
            let minutes = max(1, Int((seconds / 60).rounded(.up)))
            return style.format(now..<now.addingTimeInterval(Double(minutes) * 60))
        }
        let hours = Int((seconds / 3_600).rounded(.down))
        return style.format(now..<now.addingTimeInterval(Double(hours) * 3_600))
    }

    /// "12:34" for a moment of today, "18 Dec, 21:30" otherwise.
    static func absolute(_ date: Date, locale: Locale, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) {
            return date.formatted(Date.FormatStyle().hour().minute().locale(locale))
        }
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().hour().minute().locale(locale))
    }
}
