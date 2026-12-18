import SwiftUI

/// The strings of the interface language. Set at the root of every scene by `interfaceLanguage(_:)`.
private struct StringsKey: EnvironmentKey {
    static let defaultValue = Bundle.main
}

extension EnvironmentValues {
    /// The table with the strings of the interface language. Every `String(localized:)` of the app
    /// reads it: without the bundle it would follow the system language, not the setting.
    var strings: Bundle {
        get { self[StringsKey.self] }
        set { self[StringsKey.self] = newValue }
    }
}

extension View {
    /// Shows the content in the interface language chosen in settings, and switches when the choice does.
    func interfaceLanguage(_ model: AppModel) -> some View {
        modifier(InterfaceLanguageModifier(model: model))
    }
}

/// SwiftUI's own strings — `Text("…")` and the titles of controls — follow the locale of the environment.
private struct InterfaceLanguageModifier: ViewModifier {
    let model: AppModel
    /// The locale of the system, as the environment has it.
    @Environment(\.locale) private var systemLocale

    func body(content: Content) -> some View {
        let language = model.interfaceLanguage
        content
            .environment(\.locale, language.locale(system: systemLocale))
            .environment(\.strings, language.bundle())
    }
}
