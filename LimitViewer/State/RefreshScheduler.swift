import Foundation

/// The timer of a provider.
@MainActor
protocol RefreshScheduling: AnyObject {
    /// Drops the wait that is pending, if there is one.
    func cancel()
    /// Calls `action` once, after `delay` of awake time.
    func schedule(after delay: Duration, action: @escaping @MainActor () async -> Void)
}

/// Waits, then fires once. One per provider.
///
/// The wait runs on the clock that stops while the Mac sleeps, so an interval is counted
/// in awake time only, and no request is triggered by waking the Mac up.
@MainActor
final class RefreshScheduler: RefreshScheduling {
    private let clock = SuspendingClock()
    private var sleeper: Task<Void, Never>?
    /// Distinguishes the current wait from the ones that were cancelled.
    private var generation = 0

    func cancel() {
        sleeper?.cancel()
        sleeper = nil
        generation += 1
    }

    /// Calls `action` once, after `delay` of awake time.
    /// The action may cancel the scheduler: that does not cancel the action itself.
    func schedule(after delay: Duration, action: @escaping @MainActor () async -> Void) {
        cancel()
        generation += 1
        let scheduledGeneration = generation
        sleeper = Task { @MainActor in
            do {
                try await clock.sleep(for: delay, tolerance: .seconds(1))
            } catch {
                return
            }
            // The plan changed while this wait was running: it is obsolete.
            guard scheduledGeneration == generation else { return }
            // The wait is over, so the handle is dropped: the action cancels the scheduler itself
            // (a refresh drops the pending wait), and that must not cancel the task it runs in.
            sleeper = nil
            await action()
        }
    }
}
