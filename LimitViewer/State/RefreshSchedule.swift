import Foundation

/// Scheduling rules shared by every provider. Pure functions, no state.
nonisolated enum RefreshSchedule {
    /// Shared interval of a fresh installation, in minutes.
    static let defaultMinutes = 5
    /// Allowed interval, in minutes.
    static let range: ClosedRange<Int> = 1...1440
    /// Wait before the first retry after an error. Doubles with every failure in a row.
    static let firstRetryDelay = Duration.seconds(60)

    static func clampMinutes(_ minutes: Int) -> Int {
        min(max(minutes, range.lowerBound), range.upperBound)
    }

    static func duration(minutes: Int) -> Duration {
        .seconds(clampMinutes(minutes) * 60)
    }

    /// Minutes a provider's timer runs with: its own when the override is on, otherwise the shared ones.
    static func effectiveMinutes(general: Int, overrideEnabled: Bool, overrideMinutes: Int) -> Int {
        clampMinutes(overrideEnabled ? overrideMinutes : general)
    }

    /// Delay before the next request.
    ///
    /// After a success it is the interval. After `failures` failed requests in a row it is
    /// 1, 2, 4, 8... minutes, but never longer than the interval.
    static func delay(afterFailures failures: Int, interval: Duration) -> Duration {
        guard failures > 0 else { return interval }
        var delay = firstRetryDelay
        for _ in 1..<failures {
            delay = delay * 2
            if delay >= interval { return interval }
        }
        return min(delay, interval)
    }
}
