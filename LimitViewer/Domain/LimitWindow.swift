import Foundation

/// A limit window as reported by a provider.
nonisolated enum LimitWindowKind: String, Codable, Hashable, Sendable, CaseIterable {
    /// The rolling five-hour window.
    case fiveHour
    /// The weekly window.
    case weekly

    /// Order in the status item and in the panel.
    static let displayOrder: [LimitWindowKind] = [.fiveHour, .weekly]

    /// Title in the strings of the interface language.
    func title(bundle: Bundle) -> String {
        switch self {
        case .fiveHour: String(localized: "5 hours", bundle: bundle)
        case .weekly: String(localized: "Week", bundle: bundle)
        }
    }
}

/// Credits available and spent in one limit window.
nonisolated struct LimitWindow: Codable, Hashable, Sendable {
    let kind: LimitWindowKind
    /// Total credits in the window.
    let limit: Int
    /// Credits spent in the window.
    let used: Int
    /// Credits left in the window.
    let remaining: Int
    /// When the window resets. Nil when the provider did not report it.
    let resetAt: Date?

    /// Share of credits left, 0...1.
    var remainingFraction: Double {
        guard limit > 0, remaining > 0 else { return 0 }
        return min(1, Double(remaining) / Double(limit))
    }

    /// Share of credits left in whole percents, rounded to the nearest one.
    var remainingPercent: Int {
        Int((remainingFraction * 100).rounded())
    }
}

/// One successful response from a provider.
nonisolated struct ProviderSnapshot: Codable, Hashable, Sendable {
    /// Plan level as reported by the provider, for example "pro".
    let planLevel: String
    /// Limit windows in display order.
    let windows: [LimitWindow]
    /// When the snapshot was received.
    let fetchedAt: Date

    func window(_ kind: LimitWindowKind) -> LimitWindow? {
        windows.first { $0.kind == kind }
    }
}
