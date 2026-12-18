import SwiftUI

/// The per-provider interval: locked while the override is off, active while it is on.
/// Shared by every provider.
struct IntervalOverrideSection: View {
    @Environment(\.strings) private var strings
    @Binding var isEnabled: Bool
    @Binding var minutes: Int
    /// The shared interval, shown in the caption while the override is off.
    let sharedMinutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Override refresh interval", isOn: $isEnabled)
            IntervalField(label: "Override refresh interval", minutes: $minutes)
                .disabled(!isEnabled)
            if !isEnabled {
                Text(String(format: String(localized: "Uses the shared interval: %d min", bundle: strings), sharedMinutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
