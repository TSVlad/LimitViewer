import SwiftUI

@main
struct LimitViewerApp: App {
    @State private var model: AppModel

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        Task { await model.start() }
    }

    var body: some Scene {
        // One status item and panel per provider. Every scene is shown in the interface language of the settings.
        MenuBarExtra {
            if let zai = model.provider(id: ZAIProvider.identifier) {
                ProviderPanel(provider: zai)
                    .interfaceLanguage(model)
            }
        } label: {
            if let zai = model.provider(id: ZAIProvider.identifier) {
                StatusItemLabel(content: zai.display.statusItem)
                    .interfaceLanguage(model)
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
                .interfaceLanguage(model)
        }
    }
}
