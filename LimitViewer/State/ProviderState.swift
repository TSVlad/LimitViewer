import Foundation
import os

/// State of one provider: the token presence, the last snapshot, the result of the last request,
/// and the timer of automatic requests. The look of the status item and of the panel is derived
/// from it through `display`.
@MainActor
@Observable
final class ProviderState {
    /// Stable identifier. Also the key of the provider's token and settings.
    let id: String
    /// Name shown in the panel and in settings.
    let displayName: String

    private(set) var hasToken = false
    private(set) var snapshot: ProviderSnapshot?
    private(set) var lastError: ProviderError?
    private(set) var isRefreshing = false
    /// Requests failed in a row. Reset by a success.
    private(set) var consecutiveFailures = 0

    /// The token as it may be shown: masked. The value itself never leaves this type.
    var maskedToken: String? { cachedToken.map(TokenMasking.mask) }

    /// Minutes this provider's timer runs with: its own if the override is on, otherwise the shared ones.
    var effectiveIntervalMinutes: Int { settings.effectiveIntervalMinutes(for: id) }

    var display: ProviderDisplayState {
        ProviderDisplayState(hasToken: hasToken, snapshot: snapshot, lastError: lastError, isRefreshing: isRefreshing)
    }

    private let provider: any Provider
    private let tokens: any TokenStoring
    private let settings: SettingsStore
    private let scheduler: any RefreshScheduling
    private let log: Logger

    /// The token as read from the keychain. Observed, so that a replaced token updates the mask in settings.
    private var cachedToken: String?
    /// When the last request finished, on the clock that pauses while the Mac sleeps.
    @ObservationIgnored private var lastFinishedAt: SuspendingClock.Instant?
    @ObservationIgnored private var isRefreshQueued = false

    /// `scheduler` is the real one; a test passes its own to see the waits and to shorten them.
    init(
        provider: any Provider,
        tokens: any TokenStoring,
        settings: SettingsStore,
        scheduler: (any RefreshScheduling)? = nil
    ) {
        self.provider = provider
        self.tokens = tokens
        self.settings = settings
        self.scheduler = scheduler ?? RefreshScheduler()
        id = provider.id
        displayName = provider.displayName
        log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LimitViewer", category: "Provider.\(provider.id)")
        // The stored snapshot is shown right away, before the first response arrives.
        snapshot = settings.loadSnapshot(for: provider.id)
    }

    /// Reads the token and, if there is one, refreshes right away. Called once at launch.
    func start() async {
        do {
            let token = try await tokens.token(for: id)
            cachedToken = token
            hasToken = token?.isEmpty == false
        } catch {
            // Without access to the stored token the provider counts as not configured.
            log.error("Could not read the token: \(String(describing: error), privacy: .public)")
        }
        if hasToken { await refresh() }
    }

    /// Requests the limits now. Does nothing without a token.
    /// A call that comes while a request is running queues one more request.
    func refresh() async {
        guard hasToken, let token = cachedToken, !token.isEmpty else { return }
        if isRefreshing {
            isRefreshQueued = true
            return
        }

        isRefreshing = true
        scheduler.cancel()
        log.debug("Limits request started")

        let result: Result<ProviderSnapshot, ProviderError>
        do {
            result = .success(try await provider.fetchLimits(token: token))
        } catch let error as ProviderError {
            result = .failure(error)
        } catch {
            // Providers report their failures as `ProviderError`; anything else is a transport problem.
            log.error("Unexpected error: \(String(describing: error), privacy: .public)")
            result = .failure(.noConnection)
        }
        lastFinishedAt = SuspendingClock.now
        log.debug("Limits request finished: \(String(describing: result), privacy: .public)")

        // The token was replaced or deleted while the request was running: its result is obsolete.
        let isCurrent = hasToken && cachedToken == token
        if isCurrent { apply(result) }
        isRefreshing = false

        if isRefreshQueued || (hasToken && !isCurrent) {
            isRefreshQueued = false
            await refresh()
        } else {
            scheduleNext()
        }
    }

    /// Stores a new token and requests the limits right away, without waiting for the answer.
    /// The answer shows up in `display`: "checking" while the request runs, its result after.
    func saveToken(_ token: String) async throws {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try await tokens.setToken(trimmed, for: id)
        cachedToken = trimmed
        hasToken = true
        consecutiveFailures = 0
        lastFinishedAt = nil

        // A request with the previous token may still be running: the new one is queued behind it.
        if isRefreshing {
            isRefreshQueued = true
        } else {
            Task { await refresh() }
        }
    }

    /// Removes the token, stops the requests and forgets the stored snapshot.
    func deleteToken() async throws {
        try await tokens.deleteToken(for: id)
        cachedToken = nil
        hasToken = false
        scheduler.cancel()
        snapshot = nil
        lastError = nil
        consecutiveFailures = 0
        lastFinishedAt = nil
        settings.removeSnapshot(for: id)
    }

    /// Plans the next automatic request: the delay, counted from the moment the previous request
    /// finished. Called after every request and whenever the interval settings change.
    func scheduleNext() {
        scheduler.cancel()
        guard hasToken, !isRefreshing, let lastFinishedAt else { return }
        let interval = RefreshSchedule.duration(minutes: effectiveIntervalMinutes)
        let delay = RefreshSchedule.delay(afterFailures: consecutiveFailures, interval: interval)
        let remaining = max(.zero, delay - (SuspendingClock.now - lastFinishedAt))
        log.debug("Next limits request in \(remaining, privacy: .public)")
        scheduler.schedule(after: remaining) { [weak self] in await self?.refresh() }
    }

    private func apply(_ result: Result<ProviderSnapshot, ProviderError>) {
        switch result {
        case .success(let snapshot):
            self.snapshot = snapshot
            lastError = nil
            consecutiveFailures = 0
            settings.saveSnapshot(snapshot, for: id)
        case .failure(let error):
            lastError = error
            consecutiveFailures += 1
        }
    }
}
