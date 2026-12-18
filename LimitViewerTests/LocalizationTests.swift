import Foundation
import Testing
@testable import LimitViewer

/// Both interface languages ship with the app as a table of its own, so that either can be chosen
/// in settings: the keys are the English texts, and the English table repeats them.
@Suite("Localization")
struct LocalizationTests {
    /// A language's table of the host app.
    private func table(_ localization: String) throws -> [String: String] {
        let url = try #require(
            Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: localization)
        )
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: String])
    }

    @Test func theAppOffersEnglishAndRussian() {
        // English is the development language; Russian is the localization added to it.
        #expect(Bundle.main.developmentLocalization == "en")
        #expect(Bundle.main.localizations.contains("en"))
        #expect(Bundle.main.localizations.contains("ru"))
    }

    /// A few strings of every part of the interface.
    @Test(arguments: [
        ("Refresh", "Обновить"),
        ("Settings", "Настройки"),
        ("Quit LimitViewer", "Завершить LimitViewer"),
        ("Token rejected — check it in Settings", "Токен не подошёл — проверьте его в настройках"),
        ("Resets in %1$@ · %2$@", "Сброс через %1$@ · %2$@"),
        ("Language", "Язык"),
        ("System", "Системный"),
    ])
    func russianTableHoldsTheTranslations(key: String, value: String) throws {
        let table = try table("ru")

        #expect(table[key] == value)
    }

    @Test func everyRussianStringIsFilledIn() throws {
        let table = try table("ru")

        #expect(!table.isEmpty)
        // A value without a single Cyrillic letter was left untranslated.
        #expect(table.values.allSatisfy { value in
            value.range(of: #"[А-Яа-яЁё]"#, options: .regularExpression) != nil
        })
    }

    @Test(arguments: ["Refresh", "Settings", "5 hours", "Left %1$@ of %2$@"])
    func englishTableHoldsTheSourceStrings(key: String) throws {
        #expect(try table("en")[key] == key)
    }

    @Test func bothTablesHoldTheSameStrings() throws {
        let english = try table("en")
        let russian = try table("ru")

        // A string of one table and not of the other would be missing in that language.
        #expect(Set(english.keys) == Set(russian.keys))
        #expect(!english.isEmpty)
    }
}
