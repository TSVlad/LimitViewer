import SwiftUI

/// Menu bar panel of one provider. Reads the provider state and passes plain values down.
struct ProviderPanel: View {
    let provider: ProviderState

    var body: some View {
        let display = provider.display
        PanelBody(
            providerName: provider.displayName,
            content: display.panel,
            isRefreshing: provider.isRefreshing,
            onRefresh: { Task { await provider.refresh() } }
        )
    }
}

/// The panel in one state. Takes values only, so every state can be previewed without a provider.
struct PanelBody: View {
    let providerName: String
    let content: PanelContent
    let isRefreshing: Bool
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch content {
            case .notConfigured:
                NotConfiguredView(providerName: providerName)
            case .loading:
                LoadingView()
            case .failed(let error):
                FailureView(providerName: providerName, error: error, onRetry: onRefresh)
            case .upToDate(let snapshot):
                SnapshotView(providerName: providerName, snapshot: snapshot, error: nil, isRefreshing: isRefreshing, onRefresh: onRefresh)
            case .stale(let snapshot, let error):
                SnapshotView(providerName: providerName, snapshot: snapshot, error: error, isRefreshing: isRefreshing, onRefresh: onRefresh)
            }
            Divider()
            PanelFooter()
        }
        .padding()
        .frame(width: 320)
    }
}

private struct NotConfiguredView: View {
    let providerName: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "gauge")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(providerName).font(.headline)
                Text("Token is not set. Add the token in Settings.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct LoadingView: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("Updating…")
                .foregroundStyle(.secondary)
        }
    }
}

private struct FailureView: View {
    @Environment(\.strings) private var strings
    let providerName: String
    let error: ProviderError
    let onRetry: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 6) {
                Text(providerName).font(.headline)
                Text(error.message(bundle: strings))
                    .foregroundStyle(.secondary)
                Button("Retry", action: onRetry)
            }
        }
    }
}

private struct SnapshotView: View {
    @Environment(\.locale) private var locale
    @Environment(\.strings) private var strings
    let providerName: String
    let snapshot: ProviderSnapshot
    let error: ProviderError?
    let isRefreshing: Bool
    let onRefresh: () -> Void

    var body: some View {
        // Relative times and countdowns are recalculated once a minute.
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 12) {
                header
                if let error {
                    ErrorBanner(error: error, updatedAt: snapshot.fetchedAt)
                }
                ForEach(snapshot.windows, id: \.kind) { window in
                    LimitWindowCard(window: window, now: context.date)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(providerName).font(.headline)
                    if !snapshot.planLevel.isEmpty {
                        Text(snapshot.planLevel.localizedCapitalized)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: .capsule)
                    }
                }
                // The text depends on the current time, so the timeline re-evaluates it.
                TimelineView(.everyMinute) { _ in
                    Text(updatedText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(action: onRefresh) {
                if isRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .disabled(isRefreshing)
            .help("Refresh")
        }
    }

    private var updatedText: String {
        String(
            format: String(localized: "Updated %@ (%@)", bundle: strings),
            LimitTimeText.absolute(snapshot.fetchedAt, locale: locale),
            snapshot.fetchedAt.formatted(.relative(presentation: .named).locale(locale))
        )
    }
}

/// Shown when the last request failed but the previous snapshot is still on screen.
private struct ErrorBanner: View {
    @Environment(\.locale) private var locale
    @Environment(\.strings) private var strings
    let error: ProviderError
    let updatedAt: Date

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 2) {
                Text(error.message(bundle: strings))
                Text(String(
                    format: String(localized: "Last successful update %@", bundle: strings),
                    LimitTimeText.absolute(updatedAt, locale: locale)
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.red.opacity(0.12), in: .rect(cornerRadius: 8))
    }
}

/// Same in every state: the way to the settings and the way out.
private struct PanelFooter: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HStack {
            Button("Settings") { SettingsOpener.shared.open(openSettings) }
            Spacer()
            Menu {
                Button("Quit LimitViewer") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More")
        }
    }
}

#Preview("Not configured") {
    PanelBody(providerName: "z.ai", content: .notConfigured, isRefreshing: false, onRefresh: {})
}

#Preview("Loading") {
    PanelBody(providerName: "z.ai", content: .loading, isRefreshing: true, onRefresh: {})
}

#Preview("Failed") {
    PanelBody(providerName: "z.ai", content: .failed(.noConnection), isRefreshing: false, onRefresh: {})
}

#Preview("Up to date") {
    PanelBody(providerName: "z.ai", content: .upToDate(PreviewSamples.snapshot), isRefreshing: false, onRefresh: {})
}

#Preview("Stale") {
    PanelBody(providerName: "z.ai", content: .stale(PreviewSamples.snapshot, error: .timeout), isRefreshing: false, onRefresh: {})
}

#Preview("Low limits") {
    PanelBody(providerName: "z.ai", content: .upToDate(PreviewSamples.lowSnapshot), isRefreshing: false, onRefresh: {})
}
