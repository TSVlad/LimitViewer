import Foundation
import Testing
@testable import LimitViewer

/// The automatic requests of one provider: what its timer is asked to wait, and what happens when it fires.
/// Real time, with every wait much shorter than asked. The rules of the schedule themselves
/// are in `RefreshScheduleTests`.
@MainActor
@Suite("Provider timer", .serialized)
struct ProviderTimerTests {
    /// Saves the token and waits until the first request is over and the next one is planned.
    private func start(
        _ provider: StubProvider,
        minutes: Int = 5,
        speedUp: Double = 1_000
    ) async throws -> (state: ProviderState, scheduler: RecordingScheduler, settings: SettingsStore) {
        let scheduler = RecordingScheduler(speedUp: speedUp)
        let settings = SettingsStore(defaults: MemoryDefaults())
        settings.setRefreshIntervalMinutes(minutes)
        let state = ProviderState(
            provider: provider,
            tokens: MemoryTokenStore(),
            settings: settings,
            scheduler: scheduler
        )

        try await state.saveToken("token")
        await waitUntil { provider.requestedTokens.count == 1 && scheduler.requestedDelays.count == 1 }

        return (state, scheduler, settings)
    }

    /// A wait is the planned one less the moments passed since the request finished.
    private func expectPlanned(
        _ planned: Duration,
        askedAs asked: Duration?,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let asked = try #require(asked, sourceLocation: sourceLocation)
        #expect(((planned - .seconds(1))...planned).contains(asked), sourceLocation: sourceLocation)
    }

    /// The bug of 2026-12-21: a request from the timer ran in the task of the timer itself, was cancelled
    /// by the `refresh()` it started, and failed as "no connection".
    @Test func aRequestFromTheTimerReachesTheProviderAndSucceeds() async throws {
        let provider = StubProvider()
        let started = try await start(provider)

        await waitUntil { provider.requestedTokens.count >= 2 && !started.state.isRefreshing }

        #expect(provider.requestedTokens.count >= 2)
        #expect(started.state.lastError == nil)
        #expect(started.state.consecutiveFailures == 0)
    }

    @Test func afterASuccessTheNextRequestIsAskedOneIntervalLater() async throws {
        let provider = StubProvider()
        let started = try await start(provider, minutes: 5)

        try expectPlanned(RefreshSchedule.duration(minutes: 5), askedAs: started.scheduler.requestedDelays.first)
    }

    @Test func failedRequestsAreAskedForAfterOneTwoFourMinutesUpToTheInterval() async throws {
        let provider = StubProvider()
        provider.respond = { _ in throw ProviderError.noConnection }
        let started = try await start(provider)

        // The first request has failed; four waits follow it before the test looks.
        await waitUntil(timeout: .seconds(10)) { started.scheduler.requestedDelays.count == 4 }

        for (wait, minutes) in zip(started.scheduler.requestedDelays, [1, 2, 4, 5]) {
            try expectPlanned(.seconds(minutes * 60), askedAs: wait)
        }
        #expect(started.state.consecutiveFailures >= 4)
    }

    @Test func aShortenedIntervalIsCountedFromTheLastFinishedRequest() async throws {
        let provider = StubProvider()
        // A thousand times shorter would leave the old wait a third of a second: too little room to replace it.
        let started = try await start(provider, minutes: 5, speedUp: 300)

        // What `AppModel.setRefreshIntervalMinutes` does.
        started.settings.setRefreshIntervalMinutes(1)
        started.state.scheduleNext()

        // The old wait is dropped. The new one runs from the moment the request finished, not from the change.
        #expect(started.scheduler.requestedDelays.count == 2)
        try expectPlanned(.seconds(60), askedAs: started.scheduler.requestedDelays.last)

        await waitUntil { provider.requestedTokens.count >= 2 }
        #expect(provider.requestedTokens.count >= 2)
    }
}
