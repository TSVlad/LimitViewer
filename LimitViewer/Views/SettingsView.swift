import SwiftUI

/// The Settings window: the "General" tab and a tab per provider.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gear") }
            ForEach(model.providers, id: \.id) { provider in
                ProviderSettingsTab(provider: provider)
                    .tabItem { Label(provider.displayName, systemImage: "key") }
            }
        }
        .frame(minWidth: 440, minHeight: 220)
    }
}

/// Minutes editor shared by the shared interval and the per-provider override:
/// a number field, a stepper and the unit.
struct IntervalField: View {
    let label: LocalizedStringKey
    @Binding var minutes: Int

    var body: some View {
        HStack(spacing: 4) {
            // Without a title. In a grouped form macOS draws a field's title as a label,
            // which would repeat the label of the row and squeeze the field.
            TextField("", value: $minutes, format: .number)
                .multilineTextAlignment(.trailing)
                .frame(width: 56)
                .accessibilityLabel(label)
            Stepper(label, value: $minutes, in: RefreshSchedule.range)
                .labelsHidden()
            Text("min")
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SettingsView()
        .environment(AppModel(settings: SettingsStore(defaults: UserDefaults(suiteName: "preview")!)))
}
