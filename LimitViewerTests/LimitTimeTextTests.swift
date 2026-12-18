import Foundation
import Testing
@testable import LimitViewer

/// Time texts of the panel. The system formats them for the given locale.
@Suite("Limit time texts")
struct LimitTimeTextTests {
    private let now = Date(timeIntervalSince1970: 1_797_600_000)
    private let english = InterfaceLanguage.english.bundle()
    private let russian = InterfaceLanguage.russian.bundle()

    @Test(arguments: [
        (Locale(identifier: "en_US"), "2 hr, 15 min"),
        (Locale(identifier: "ru_RU"), "2 ч 15 мин"),
    ])
    func countdownIsHoursAndMinutesUnderADay(locale: Locale, text: String) {
        let resetAt = now.addingTimeInterval(2 * 3_600 + 15 * 60)

        #expect(LimitTimeText.countdown(until: resetAt, now: now, bundle: english, locale: locale) == text)
    }

    @Test(arguments: [
        (Locale(identifier: "en_US"), "3 days, 4 hr"),
        (Locale(identifier: "ru_RU"), "3 дн 4 ч"),
    ])
    func countdownIsDaysAndHoursFromADayUp(locale: Locale, text: String) {
        let resetAt = now.addingTimeInterval(3 * 86_400 + 4 * 3_600)

        #expect(LimitTimeText.countdown(until: resetAt, now: now, bundle: english, locale: locale) == text)
    }

    @Test(arguments: [
        (Locale(identifier: "en_US"), "1 min"),
        (Locale(identifier: "ru_RU"), "1 мин"),
    ])
    func lessThanAMinuteCountsAsOneMinute(locale: Locale, text: String) {
        // Seconds never show up, and the countdown never reaches zero before the reset.
        #expect(LimitTimeText.countdown(until: now.addingTimeInterval(30), now: now, bundle: english, locale: locale) == text)
        #expect(LimitTimeText.countdown(until: now.addingTimeInterval(45 * 60 + 20), now: now, bundle: english, locale: locale) != text)
    }

    @Test(arguments: [
        (InterfaceLanguage.english, Locale(identifier: "en_US"), "Reset time passed"),
        (InterfaceLanguage.russian, Locale(identifier: "ru_RU"), "Время сброса прошло"),
    ])
    func aResetTimeThatPassedIsReportedInTheInterfaceLanguage(language: InterfaceLanguage, locale: Locale, text: String) {
        // A sentence in the strings of the interface, whatever the language of the system.
        let countdown = LimitTimeText.countdown(until: now.addingTimeInterval(-1), now: now, bundle: language.bundle(), locale: locale)

        #expect(countdown == text)
        #expect(countdown.allSatisfy { !$0.isNumber })
    }

    @Test func aResetTimeAbsurdlyFarAwayIsShownAsTheLongestSpan() {
        // The whole hours of such a span do not fit an Int; converting them crashed.
        let locale = Locale(identifier: "en_US")
        let longest = now.addingTimeInterval(LimitTimeText.longestCountdown)
        let farAway = now.addingTimeInterval(1e300)

        #expect(LimitTimeText.countdown(until: farAway, now: now, bundle: english, locale: locale)
            == LimitTimeText.countdown(until: longest, now: now, bundle: english, locale: locale))
    }

    @Test(arguments: [Locale(identifier: "en_US"), Locale(identifier: "ru_RU")])
    func aMomentOfTodayIsShownAsClockTime(locale: Locale) {
        // It has to be the real present: "today" moves with the calendar.
        let text = LimitTimeText.absolute(.now, locale: locale, calendar: utc)

        // Clock time: "11:51", "11:51 AM" (with a non-breaking space) or "11.51", as the locale writes it.
        #expect(text.range(of: #"^\d{1,2}[.:]\d{2}(\s*(AM|PM))?$"#, options: .regularExpression) != nil)
    }

    @Test(arguments: [Locale(identifier: "en_US"), Locale(identifier: "ru_RU")])
    func aMomentOfAnotherDayIsShownWithItsDate(locale: Locale) {
        // Counted from the real present, like "today" is: two days ahead is always another day.
        // A fixed date here is "today" once, and the test failed on that day.
        let anotherDay = Date.now.addingTimeInterval(2 * 86_400)
        #expect(!utc.isDateInToday(anotherDay))

        let text = LimitTimeText.absolute(anotherDay, locale: locale, calendar: utc)

        // The name of the month is what tells the days apart.
        #expect(text.range(of: #"[A-Za-zА-Яа-я]{3}"#, options: .regularExpression) != nil)
    }

    /// A fixed time zone, so that the tests do not depend on where the machine is.
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
}
