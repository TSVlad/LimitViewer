import Foundation
import Testing
@testable import LimitViewer

/// The life cycle of one provider: requests, their results, and the stored snapshot.
/// The provider is a stub and the tokens stay in memory: no network and no keychain.
@MainActor
@Suite("Provider state", .serialized)
struct ProviderStateTests {
    private let defaults = MemoryDefaults()

    /// A state over fresh in-memory tokens, unless the test passes its own store.
    private func makeState(
        _ provider: StubProvider,
        tokens: MemoryTokenStore? = nil
    ) -> ProviderState {
        ProviderState(
            provider: provider,
            tokens: tokens ?? MemoryTokenStore(),
            settings: SettingsStore(defaults: defaults)
        )
    }

    @Test func nothingIsRequestedWithoutAToken() async {
        let provider = StubProvider()
        let state = makeState(provider)

        await state.start()
        await state.refresh()

        #expect(provider.requestedTokens.isEmpty)
        #expect(!state.hasToken)
        #expect(state.maskedToken == nil)
        #expect(state.display == ProviderDisplayState(hasToken: false, snapshot: nil, lastError: nil, isRefreshing: false))
    }

    @Test func savingATokenRequestsAtOnceAndKeepsTheSnapshot() async throws {
        let provider = StubProvider()
        let tokens = MemoryTokenStore()
        let state = makeState(provider, tokens: tokens)

        // Spaces and line breaks come with a copy-paste; they are dropped.
        try await state.saveToken("  secret-token-1234 \n")
        await waitUntil { provider.requestedTokens.count == 1 && !state.isRefreshing }

        #expect(tokens.tokens["stub"] == "secret-token-1234")
        #expect(provider.requestedTokens == ["secret-token-1234"])
        #expect(state.hasToken)
        #expect(state.maskedToken == "••••••••1234")
        #expect(state.snapshot == StubProvider.sample)
        #expect(state.lastError == nil)
        #expect(state.consecutiveFailures == 0)
        #expect(state.display.statusItem == .values(text: "58% · 92%"))
        #expect(state.display.tokenStatus == .accepted(planLevel: "pro"))
        // Stored, to be shown before the first response after a relaunch.
        #expect(SettingsStore(defaults: defaults).loadSnapshot(for: "stub") == StubProvider.sample)
    }

    @Test func savingATokenDoesNotWaitForTheAnswer() async throws {
        // The request is held back, yet saving returns at once: the form in settings closes right away.
        let gate = Gate()
        let slow = StubProvider()
        slow.respond = { _ in
            await gate.wait()
            return StubProvider.sample
        }
        let state = makeState(slow)

        try await state.saveToken("token")
        await waitUntil { slow.requestedTokens == ["token"] }

        #expect(state.hasToken)
        #expect(state.isRefreshing)
        #expect(state.display.tokenStatus == .checking)
        #expect(state.display.panel == .loading)
        #expect(state.display.statusItem == .gauge)
    }

    @Test func aBlankTokenIsNotSaved() async throws {
        let provider = StubProvider()
        let tokens = MemoryTokenStore()
        let state = makeState(provider, tokens: tokens)

        try await state.saveToken("  \n\t ")

        #expect(tokens.tokens.isEmpty)
        #expect(provider.requestedTokens.isEmpty)
        #expect(!state.hasToken)
    }

    @Test func aFailedRequestIsReported() async throws {
        let provider = StubProvider()
        provider.respond = { _ in throw ProviderError.noConnection }
        let state = makeState(provider)

        try await state.saveToken("token")
        await waitUntil { state.lastError != nil }

        #expect(state.lastError == .noConnection)
        #expect(state.consecutiveFailures == 1)
        #expect(state.snapshot == nil)
        #expect(state.display.statusItem == .warning)
        #expect(state.display.panel == .failed(.noConnection))
        #expect(state.display.tokenStatus == .failed(.noConnection))
    }

    @Test func aFailedRefreshKeepsThePreviousSnapshot() async throws {
        let provider = StubProvider()
        var isFailing = false
        provider.respond = { _ in
            if isFailing { throw ProviderError.timeout }
            return StubProvider.sample
        }
        let state = makeState(provider)

        try await state.saveToken("token")
        await waitUntil { provider.requestedTokens.count == 1 && !state.isRefreshing }
        isFailing = true
        await state.refresh()

        // The last snapshot stays on screen; only the warning is added.
        #expect(state.snapshot == StubProvider.sample)
        #expect(state.lastError == .timeout)
        #expect(state.consecutiveFailures == 1)
        #expect(state.display.statusItem == .warningValues(text: "58% · 92%"))
        #expect(state.display.panel == .stale(StubProvider.sample, error: .timeout))

        // A success clears the error and the failure count.
        isFailing = false
        await state.refresh()
        #expect(state.lastError == nil)
        #expect(state.consecutiveFailures == 0)
        #expect(state.display.statusItem == .values(text: "58% · 92%"))
    }

    @Test func deletingTheTokenStopsTheRequestsAndForgetsTheSnapshot() async throws {
        let provider = StubProvider()
        let tokens = MemoryTokenStore()
        let state = makeState(provider, tokens: tokens)
        try await state.saveToken("token")
        await waitUntil { provider.requestedTokens.count == 1 && !state.isRefreshing }
        let requestsSoFar = provider.requestedTokens.count

        try await state.deleteToken()
        await state.refresh()

        #expect(tokens.tokens.isEmpty)
        #expect(!state.hasToken)
        #expect(state.maskedToken == nil)
        #expect(state.snapshot == nil)
        #expect(state.lastError == nil)
        #expect(SettingsStore(defaults: defaults).loadSnapshot(for: "stub") == nil)
        #expect(state.display.panel == .notConfigured)
        #expect(provider.requestedTokens.count == requestsSoFar)
    }

    @Test func theStoredSnapshotIsShownBeforeTheFirstResponse() async throws {
        // A previous run received the snapshot with this token and stored it.
        let tokens = MemoryTokenStore()
        let previousRun = makeState(StubProvider(), tokens: tokens)
        try await previousRun.saveToken("token")
        await waitUntil { previousRun.snapshot != nil && !previousRun.isRefreshing }

        // After a relaunch the first request is still on its way.
        let gate = Gate()
        let slow = StubProvider()
        slow.respond = { _ in
            await gate.wait()
            return StubProvider.sample
        }
        let relaunched = makeState(slow, tokens: tokens)
        #expect(relaunched.snapshot == StubProvider.sample)

        Task { await relaunched.start() }
        await waitUntil { slow.requestedTokens == ["token"] }

        // The stored snapshot is on screen, and the running request changes nothing but the button.
        #expect(relaunched.isRefreshing)
        #expect(relaunched.display.statusItem == .values(text: "58% · 92%"))
        #expect(relaunched.display.panel == .upToDate(StubProvider.sample))

        gate.open()
        await waitUntil { !relaunched.isRefreshing }
        #expect(!relaunched.isRefreshing)
        #expect(relaunched.snapshot == StubProvider.sample)
    }

    @Test func aCallThatComesWhileARequestRunsQueuesOneRequest() async throws {
        let gate = Gate()
        let slow = StubProvider()
        slow.respond = { _ in
            await gate.wait()
            return StubProvider.sample
        }
        let state = makeState(slow)

        try await state.saveToken("token")
        await waitUntil { slow.requestedTokens == ["token"] }
        #expect(state.isRefreshing)

        // Two more calls while the first request runs: one queued request, not two.
        await state.refresh()
        await state.refresh()
        #expect(slow.requestedTokens == ["token"])

        gate.open()
        await waitUntil { !state.isRefreshing }
        #expect(slow.requestedTokens == ["token", "token"])
        #expect(state.snapshot == StubProvider.sample)
    }

    @Test func theAnswerToAReplacedTokenIsDiscarded() async throws {
        let gate = Gate()
        let slow = StubProvider()
        slow.respond = { token in
            if token == "old" { await gate.wait() }
            return StubProvider.snapshot(planLevel: token)
        }
        let state = makeState(slow)

        // The request with the old token is on its way...
        try await state.saveToken("old")
        await waitUntil { slow.requestedTokens == ["old"] }

        // ...when the token is replaced. "new" is short, so its mask shows no characters.
        try await state.saveToken("new")
        #expect(state.maskedToken == "••••••••")

        gate.open()
        await waitUntil { !state.isRefreshing }
        #expect(slow.requestedTokens == ["old", "new"])
        // Only the answer to the new token was applied.
        #expect(state.snapshot == StubProvider.snapshot(planLevel: "new"))
    }

    @Test func theTokenIsReadAtStart() async throws {
        let tokens = MemoryTokenStore()
        try await tokens.setToken("stored", for: "stub")
        let provider = StubProvider()
        let state = makeState(provider, tokens: tokens)

        await state.start()

        #expect(provider.requestedTokens == ["stored"])
        #expect(state.maskedToken == "••••••••ored")
        #expect(state.snapshot == StubProvider.sample)
    }

    @Test func aTokenThatCannotBeStoredLeavesTheProviderNotConfigured() async throws {
        struct Refused: Error {}
        let tokens = MemoryTokenStore()
        tokens.error = Refused()
        let provider = StubProvider()
        let state = makeState(provider, tokens: tokens)

        await #expect(throws: Refused.self) { try await state.saveToken("token") }

        #expect(!state.hasToken)
        #expect(provider.requestedTokens.isEmpty)
    }
}
