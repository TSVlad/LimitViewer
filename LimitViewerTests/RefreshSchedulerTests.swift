import Foundation
import Testing
@testable import LimitViewer

/// The wait before an automatic request. Real time, with short delays and wide margins.
@Suite("Refresh scheduler", .serialized)
struct RefreshSchedulerTests {
    private let clock = SuspendingClock()

    @Test func itFiresOnceAfterTheDelay() async throws {
        let scheduler = RefreshScheduler()
        var fired = 0

        scheduler.schedule(after: .milliseconds(100)) { fired += 1 }
        #expect(fired == 0)

        try await clock.sleep(for: .seconds(1))
        #expect(fired == 1)
    }

    @Test func cancelStopsTheWait() async throws {
        let scheduler = RefreshScheduler()
        var fired = 0

        scheduler.schedule(after: .milliseconds(150)) { fired += 1 }
        scheduler.cancel()

        try await clock.sleep(for: .seconds(1))
        #expect(fired == 0)
    }

    @Test func aNewScheduleReplacesTheOldOne() async throws {
        let scheduler = RefreshScheduler()
        var replaced = 0
        var current = 0

        scheduler.schedule(after: .milliseconds(150)) { replaced += 1 }
        scheduler.schedule(after: .milliseconds(50)) { current += 1 }

        try await clock.sleep(for: .seconds(1))
        #expect(replaced == 0)
        #expect(current == 1)
    }

    @Test func aWaitThatWasAlreadyDueFiresRightAway() async throws {
        let scheduler = RefreshScheduler()
        var fired = 0

        // What happens when the interval was shortened after the old one had run out.
        scheduler.schedule(after: .zero) { fired += 1 }

        try await clock.sleep(for: .milliseconds(300))
        #expect(fired == 1)
    }

    @Test func anActionThatCancelsTheSchedulerIsNotCancelledItself() async throws {
        let scheduler = RefreshScheduler()
        var wasCancelled: Bool?

        // A refresh drops the pending wait first thing. The request it starts runs in the same task
        // and stops when that task is cancelled, as it did on every automatic refresh.
        scheduler.schedule(after: .milliseconds(100)) {
            scheduler.cancel()
            wasCancelled = Task.isCancelled
        }

        try await clock.sleep(for: .seconds(1))
        #expect(wasCancelled == false)
    }
}
