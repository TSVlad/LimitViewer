import SwiftUI

/// The "General" tab: the interface language, the shared refresh interval and launching at login.
struct GeneralSettingsTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.strings) private var strings

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: language) {
                    ForEach(InterfaceLanguage.allCases, id: \.self) { language in
                        option(language).tag(language)
                    }
                }
            }
            Section {
                LabeledContent("Refresh interval") {
                    IntervalField(label: "Refresh interval", minutes: sharedMinutes)
                }
            }
            Section {
                Toggle("Launch at login", isOn: launchAtLogin)
                if let message = model.launchAtLogin.errorMessage(bundle: strings) {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var language: Binding<InterfaceLanguage> {
        Binding(get: { model.interfaceLanguage }, set: { model.setInterfaceLanguage($0) })
    }

    /// An option of the picker. A language is named in itself, so that it is found whatever the current one is.
    private func option(_ language: InterfaceLanguage) -> some View {
        switch language {
        case .system: Text("System")
        case .english: Text(verbatim: "English")
        case .russian: Text(verbatim: "Русский")
        }
    }

    private var sharedMinutes: Binding<Int> {
        Binding(get: { model.refreshIntervalMinutes }, set: { model.setRefreshIntervalMinutes($0) })
    }

    /// Shows the registration the system reports; it falls back on its own when registering fails.
    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { model.launchAtLogin.isEnabled },
            set: { model.launchAtLogin.setEnabled($0) }
        )
    }
}

#Preview {
    GeneralSettingsTab()
        .environment(AppModel(settings: SettingsStore(defaults: UserDefaults(suiteName: "preview")!)))
}
