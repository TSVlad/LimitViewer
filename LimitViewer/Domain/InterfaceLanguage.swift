import Foundation

/// Language of the interface: the system's, or one chosen in settings.
nonisolated enum InterfaceLanguage: String, CaseIterable, Sendable {
    /// The language macOS picks for the app. The default.
    case system
    /// The language of the source strings.
    case english = "en"
    case russian = "ru"

    /// The bundle with the strings of the language. A chosen language reads its own table, whatever
    /// the language of the system is; the system language reads the app bundle as it is.
    func bundle(in app: Bundle = .main) -> Bundle {
        // The raw value is the name of the language's table in the app, for example `ru.lproj`.
        guard self != .system, let path = app.path(forResource: rawValue, ofType: "lproj") else { return app }
        return Bundle(path: path) ?? app
    }

    /// The locale of the system with this language in place of its own: dates and numbers are written
    /// in the language of the interface and keep the region and the formats of the user.
    func locale(system: Locale = .current) -> Locale {
        guard self != .system else { return system }
        var components = Locale.Components(identifier: system.identifier)
        components.languageComponents = Locale.Language.Components(
            languageCode: Locale.LanguageCode(rawValue),
            script: nil,
            region: components.languageComponents.region
        )
        return Locale(components: components)
    }
}
