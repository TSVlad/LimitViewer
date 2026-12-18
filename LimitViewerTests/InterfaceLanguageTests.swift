import AppKit
import SwiftUI
import Testing
@testable import LimitViewer

/// The language chosen in settings: where its strings come from, how it formats values,
/// and how the views follow it. The host app runs in the system language, so these tests
/// hold in whatever language that is.
@Suite("Interface language")
struct InterfaceLanguageTests {
    /// A model whose settings stay in memory, without providers.
    @MainActor
    private func model(language: InterfaceLanguage? = nil) -> AppModel {
        let model = AppModel(settings: SettingsStore(defaults: MemoryDefaults()), tokens: MemoryTokenStore(), providers: [])
        if let language { model.setInterfaceLanguage(language) }
        return model
    }

    @Test(arguments: [
        (InterfaceLanguage.english, "Refresh", "Refresh"),
        (InterfaceLanguage.english, "Could not change the token", "Could not change the token"),
        (InterfaceLanguage.russian, "Refresh", "Обновить"),
        (InterfaceLanguage.russian, "Quit LimitViewer", "Завершить LimitViewer"),
    ])
    func aChosenLanguageReadsItsOwnTable(language: InterfaceLanguage, key: String, text: String) {
        // Not the table macOS picked for the running app.
        #expect(String(localized: String.LocalizationValue(key), bundle: language.bundle()) == text)
    }

    @Test func theSystemLanguageReadsTheAppBundleAsItIs() {
        #expect(InterfaceLanguage.system.bundle() == Bundle.main)
    }

    @Test(arguments: [
        (InterfaceLanguage.english, "ru_RU", "en_RU"),
        (InterfaceLanguage.russian, "en_US", "ru_US"),
        (InterfaceLanguage.english, "de_DE@calendar=gregorian", "en_DE@calendar=gregorian"),
        (InterfaceLanguage.russian, "en_US@hours=h23", "ru_US@hours=h23"),
        (InterfaceLanguage.english, "en_GB@numbers=latn", "en_GB@numbers=latn"),
    ])
    func aChosenLanguageReplacesOnlyTheLanguageOfTheSystemLocale(
        language: InterfaceLanguage, system: String, expected: String
    ) {
        // The region and the formats of the user stay: the clock, the calendar, the digits.
        #expect(language.locale(system: Locale(identifier: system)).identifier == expected)
    }

    @Test(arguments: ["ru_RU", "en_US@hours=h23"])
    func theSystemLanguageKeepsTheLocaleOfTheSystem(identifier: String) {
        let system = Locale(identifier: identifier)

        #expect(InterfaceLanguage.system.locale(system: system) == system)
    }

    @Test(arguments: [
        (ProviderError.noConnection, "No connection to the server", "Нет соединения с сервером"),
        (ProviderError.serverError(status: 503), "Server error (HTTP 503)", "Ошибка сервера (HTTP 503)"),
        (ProviderError.apiError(code: 1_001, message: ""), "API error: 1001", "Ошибка API: 1001"),
    ])
    func anErrorIsDescribedInTheStringsOfTheLanguage(error: ProviderError, english: String, russian: String) {
        #expect(error.message(bundle: InterfaceLanguage.english.bundle()) == english)
        #expect(error.message(bundle: InterfaceLanguage.russian.bundle()) == russian)
    }

    @Test(arguments: [
        (TokenStore.Failure.keychain(-25_293), "Keychain error (code -25293)", "Ошибка связки ключей (код -25293)"),
        (TokenStore.Failure.unexpectedData, "The stored token is not text", "Сохранённый токен — не текст"),
    ])
    func aTokenStoreFailureIsDescribedInTheStringsOfTheLanguage(failure: TokenStore.Failure, english: String, russian: String) {
        // The code of the status stays in the text: the system's description of the error drops it.
        #expect(failure.message(bundle: InterfaceLanguage.english.bundle()) == english)
        #expect(failure.message(bundle: InterfaceLanguage.russian.bundle()) == russian)
    }

    @Test(arguments: [
        (LimitWindowKind.fiveHour, "5 hours", "5 часов"),
        (LimitWindowKind.weekly, "Week", "Неделя"),
    ])
    func aWindowIsTitledInTheStringsOfTheLanguage(kind: LimitWindowKind, english: String, russian: String) {
        #expect(kind.title(bundle: InterfaceLanguage.english.bundle()) == english)
        #expect(kind.title(bundle: InterfaceLanguage.russian.bundle()) == russian)
    }

    /// SwiftUI's own strings (`Text("…")`) follow the language too. They are compared as pictures:
    /// the text of a `Text` cannot be read back.
    @MainActor
    @Test(arguments: [(InterfaceLanguage.english, "Refresh"), (InterfaceLanguage.russian, "Обновить")])
    func swiftUITextsFollowTheLanguage(language: InterfaceLanguage, text: String) throws {
        let shown = try pixels(of: Text("Refresh").interfaceLanguage(model(language: language)))
        let expected = try pixels(of: Text(verbatim: text))

        #expect(shown == expected)
    }

    /// The strings the views read with `String(localized:)` come with the language too.
    /// The card is all text of that kind: no title of a control, and nothing that the locale writes differently.
    @MainActor
    @Test func viewsReadTheirStringsFromTheEnvironmentOfTheLanguage() throws {
        // Small numbers are written alike in both languages; without a reset time no clock time is written.
        let card = LimitWindowCard(window: LimitWindow(kind: .weekly, limit: 100, used: 40, remaining: 60, resetAt: nil), now: .now)
        let size = CGSize(width: 280, height: 120)

        func picture(language: InterfaceLanguage) throws -> Data {
            try pixels(of: card.interfaceLanguage(model(language: language)), size: size)
        }
        /// The same card, given the table of the language directly.
        func reference(_ language: InterfaceLanguage) throws -> Data {
            try pixels(of: card.environment(\.strings, language.bundle()), size: size)
        }

        #expect(try picture(language: .russian) == reference(.russian))
        #expect(try picture(language: .english) == reference(.english))
        #expect(try picture(language: .english) != picture(language: .russian))
    }

    /// A window that is open follows the choice, and a choice made in it takes effect: nothing has
    /// to be reopened or relaunched.
    @MainActor
    @Test func settingsFollowTheLanguageChosenWhileTheyAreOpen() async throws {
        let model = model()
        let (window, picker) = try showSettings(of: model)
        defer { window.orderOut(nil) }
        // The options are the system, English and Russian, in this order. The first is "System" in
        // English, "Системный" in Russian, and as macOS names it in the system language.
        let ofTheSystem = Bundle.main.preferredLocalizations.first == "ru" ? "Системный" : "System"

        #expect(picker.itemTitles == [ofTheSystem, "English", "Русский"])
        #expect(picker.indexOfSelectedItem == 0)

        // Russian, chosen in the window.
        try choose(2, in: picker)
        await waitUntil { model.interfaceLanguage == .russian }
        #expect(model.interfaceLanguage == .russian)
        // The options are named again, and the choice is shown in its new place.
        await waitUntil { picker.itemTitles.first == "Системный" && picker.indexOfSelectedItem == 2 }
        #expect(picker.itemTitles == ["Системный", "English", "Русский"])
        #expect(picker.indexOfSelectedItem == 2)

        // English, changed behind the window: its picker follows.
        model.setInterfaceLanguage(.english)
        await waitUntil { picker.indexOfSelectedItem == 1 }
        #expect(picker.itemTitles == ["System", "English", "Русский"])
        #expect(picker.indexOfSelectedItem == 1)

        // Back to the system, chosen in the window.
        try choose(0, in: picker)
        await waitUntil { model.interfaceLanguage == .system }
        #expect(model.interfaceLanguage == .system)
        await waitUntil { picker.itemTitles.first == ofTheSystem && picker.indexOfSelectedItem == 0 }
        #expect(picker.itemTitles == [ofTheSystem, "English", "Русский"])
        #expect(picker.indexOfSelectedItem == 0)
    }

    /// The "General" tab on screen, far outside the displays: AppKit builds the controls of a view only there.
    @MainActor
    private func showSettings(of model: AppModel) throws -> (window: NSWindow, languagePicker: NSPopUpButton) {
        let size = NSSize(width: 440, height: 260)
        let host = NSHostingView(
            rootView: GeneralSettingsTab()
                .environment(model)
                .interfaceLanguage(model)
                .frame(width: size.width, height: size.height)
        )
        let window = NSWindow(
            contentRect: NSRect(origin: NSPoint(x: -10_000, y: -10_000), size: size),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()

        let pickers = controls(of: NSPopUpButton.self, in: host)
        return (window, try #require(pickers.first { $0.itemTitles.contains("English") }))
    }

    /// Picks an option of the popup the way its menu does when the user chooses it.
    @MainActor
    private func choose(_ index: Int, in picker: NSPopUpButton) throws {
        let item = try #require(picker.item(at: index))
        NSApp.sendAction(try #require(item.action), to: item.target, from: item)
    }

    /// The controls of the kind in the view and below it.
    @MainActor
    private func controls<Control: NSControl>(of type: Control.Type, in view: NSView) -> [Control] {
        var found: [Control] = []
        func walk(_ view: NSView) {
            if let control = view as? Control { found.append(control) }
            view.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    /// Pixels of a SwiftUI-drawn view, one point each.
    @MainActor
    private func pixels<V: View>(of view: V, size: CGSize = CGSize(width: 160, height: 40)) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let context = try #require(CGContext(
            data: nil,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: Int(size.width) * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(origin: .zero, size: size))
        return Data(bytes: try #require(context.data), count: Int(size.width) * Int(size.height) * 4) as Data
    }
}
