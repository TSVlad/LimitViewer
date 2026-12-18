import SwiftUI

/// The menu bar item: the remaining limits, or a single icon in service states.
struct StatusItemLabel: View {
    let content: StatusItemContent

    var body: some View {
        switch content {
        case .gauge:
            Image(systemName: "gauge")
                .accessibilityLabel(Text("Limits"))
        case .warning:
            Image(systemName: "exclamationmark.triangle")
                .accessibilityLabel(Text("Limits are unavailable"))
        case .values(let text):
            Text(text)
        case .warningValues(let text):
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.triangle")
                Text(text)
            }
        }
    }
}
