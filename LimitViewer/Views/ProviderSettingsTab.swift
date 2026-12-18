import SwiftUI

/// The tab of one provider: its token and its interval override.
struct ProviderSettingsTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.strings) private var strings
    let provider: ProviderState

    @State private var isEditingToken = false
    @State private var tokenFailure: String?

    var body: some View {
        let interval = model.intervalSettings(for: provider)
        Form {
            Section {
                TokenSection(
                    hasToken: provider.hasToken,
                    maskedToken: provider.maskedToken,
                    status: provider.display.tokenStatus,
                    isEditing: $isEditingToken,
                    failure: $tokenFailure,
                    onSave: { try await provider.saveToken($0) },
                    onDelete: { try await provider.deleteToken() }
                )
            } header: {
                Text("Token")
            }
            Section {
                IntervalOverrideSection(
                    isEnabled: Binding(
                        get: { interval.overrideEnabled },
                        set: { model.setOverrideEnabled($0, for: provider) }
                    ),
                    minutes: Binding(
                        get: { interval.overrideMinutes ?? model.refreshIntervalMinutes },
                        set: { model.setOverrideMinutes($0, for: provider) }
                    ),
                    sharedMinutes: model.refreshIntervalMinutes
                )
            } header: {
                Text("Refresh interval")
            }
        }
        // Resolved here with the strings of the interface, not left to the alert.
        .alert(
            String(localized: "Could not change the token", bundle: strings),
            isPresented: Binding(
                get: { tokenFailure != nil },
                set: { if !$0 { tokenFailure = nil } }
            )
        ) {
            Button(String(localized: "OK", bundle: strings), role: .cancel) {}
        } message: {
            Text(tokenFailure ?? "")
        }
    }
}

#Preview {
    let model = AppModel(settings: SettingsStore(defaults: UserDefaults(suiteName: "preview")!))
    ProviderSettingsTab(provider: model.providers[0])
        .environment(model)
}
