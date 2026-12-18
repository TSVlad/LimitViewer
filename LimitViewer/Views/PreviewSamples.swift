import Foundation

/// Fixed data for previews: the example from the task.
enum PreviewSamples {
    static let snapshot = ProviderSnapshot(
        planLevel: "pro",
        windows: [
            LimitWindow(
                kind: .fiveHour,
                limit: 12_000,
                used: 4_990,
                remaining: 7_009,
                resetAt: Date.now.addingTimeInterval(2 * 3_600 + 15 * 60)
            ),
            LimitWindow(
                kind: .weekly,
                limit: 60_000,
                used: 4_990,
                remaining: 55_009,
                resetAt: Date.now.addingTimeInterval(3 * 86_400 + 4 * 3_600)
            ),
        ],
        fetchedAt: Date.now.addingTimeInterval(-5 * 60)
    )

    /// The same limits almost used up.
    static let lowSnapshot = ProviderSnapshot(
        planLevel: "pro",
        windows: [
            LimitWindow(
                kind: .fiveHour,
                limit: 12_000,
                used: 11_900,
                remaining: 100,
                resetAt: Date.now.addingTimeInterval(25 * 60)
            ),
            LimitWindow(
                kind: .weekly,
                limit: 60_000,
                used: 49_000,
                remaining: 11_000,
                resetAt: Date.now.addingTimeInterval(2 * 86_400)
            ),
        ],
        fetchedAt: Date.now.addingTimeInterval(-5 * 60)
    )
}
