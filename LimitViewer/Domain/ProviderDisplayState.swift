import Foundation

/// What the status item shows.
nonisolated enum StatusItemContent: Hashable, Sendable {
    /// No token, or no data yet.
    case gauge
    /// The last request failed and there is nothing to show.
    case warning
    /// Shares of the remaining limit, five-hour window first.
    case values(text: String)
    /// The last request failed, but the previous values are still shown.
    case warningValues(text: String)
}

/// What the panel shows.
nonisolated enum PanelContent: Hashable, Sendable {
    case notConfigured
    case loading
    case failed(ProviderError)
    case upToDate(ProviderSnapshot)
    case stale(ProviderSnapshot, error: ProviderError)
}

/// Result of the last token check, shown in the provider's settings tab.
nonisolated enum TokenStatus: Hashable, Sendable {
    case notSet
    case checking
    case accepted(planLevel: String)
    case failed(ProviderError)
}

/// Everything the status item and the panel need to know about a provider.
/// Derived from the provider state; carries no behaviour.
nonisolated struct ProviderDisplayState: Hashable, Sendable {
    var hasToken: Bool
    var snapshot: ProviderSnapshot?
    var lastError: ProviderError?
    var isRefreshing: Bool

    var statusItem: StatusItemContent {
        guard hasToken, let snapshot else { return lastError == nil ? .gauge : .warning }
        let text = Self.percentText(snapshot)
        return lastError == nil ? .values(text: text) : .warningValues(text: text)
    }

    var panel: PanelContent {
        guard hasToken else { return .notConfigured }
        guard let snapshot else {
            if isRefreshing { return .loading }
            if let lastError { return .failed(lastError) }
            return .loading
        }
        if let lastError { return .stale(snapshot, error: lastError) }
        return .upToDate(snapshot)
    }

    var tokenStatus: TokenStatus {
        guard hasToken else { return .notSet }
        if isRefreshing || (snapshot == nil && lastError == nil) { return .checking }
        if let lastError { return .failed(lastError) }
        return .accepted(planLevel: snapshot?.planLevel ?? "")
    }

    /// "58% · 92%": one value per window, in display order.
    static func percentText(_ snapshot: ProviderSnapshot) -> String {
        LimitWindowKind.displayOrder
            .compactMap(snapshot.window)
            .map { "\($0.remainingPercent)%" }
            .joined(separator: " · ")
    }
}
