import Foundation
@testable import LimitViewer

// Test doubles. The network and the keychain are never touched: the provider is a stub,
// the tokens and the settings stay in memory.

/// Settings in memory, instead of `UserDefaults`. A suite of `UserDefaults` would do as well,
/// but the tests run in parallel in one process, and a suite leaves its file behind.
@MainActor
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    // Not an override: `UserDefaults.init()` is a convenience initializer.
    // Nonisolated, so that a test can create the object in a property initializer.
    nonisolated init() {
        super.init(suiteName: nil)!
    }

    override func object(forKey defaultName: String) -> Any? {
        values[defaultName]
    }

    override func data(forKey defaultName: String) -> Data? {
        values[defaultName] as? Data
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
    }

    override func set(_ value: Int, forKey defaultName: String) {
        values[defaultName] = value
    }

    override func set(_ value: Bool, forKey defaultName: String) {
        values[defaultName] = value
    }

    override func removeObject(forKey defaultName: String) {
        values[defaultName] = nil
    }
}

/// Tokens in memory, instead of the keychain.
@MainActor
final class MemoryTokenStore: TokenStoring, Sendable {
    private(set) var tokens: [String: String] = [:]
    /// When set, every operation fails with this error.
    var error: Error?

    @MainActor
    func token(for providerID: String) async throws -> String? {
        if let error { throw error }
        return tokens[providerID]
    }

    @MainActor
    func setToken(_ token: String, for providerID: String) async throws {
        if let error { throw error }
        tokens[providerID] = token
    }

    @MainActor
    func deleteToken(for providerID: String) async throws {
        if let error { throw error }
        tokens[providerID] = nil
    }
}

/// A provider that answers as the test tells it to, and remembers every token it was asked with.
@MainActor
final class StubProvider: Provider, Sendable {
    let id: String
    let displayName: String
    /// Decides the answer for a token. Nil answers at once with `StubProvider.sample`.
    var respond: ((String) async throws -> ProviderSnapshot)?
    private(set) var requestedTokens: [String] = []

    init(id: String = "stub", displayName: String = "Stub") {
        self.id = id
        self.displayName = displayName
    }

    @MainActor
    func fetchLimits(token: String) async throws -> ProviderSnapshot {
        requestedTokens.append(token)
        // Like a network request, a cancelled task fails instead of answering.
        try Task.checkCancellation()
        return try await (respond ?? Self.answerWithSample)(token)
    }

    /// The example of the task: 58% and 92% left.
    static let sample = snapshot(planLevel: "pro")

    static func snapshot(planLevel: String) -> ProviderSnapshot {
        ProviderSnapshot(
            planLevel: planLevel,
            windows: [
                LimitWindow(kind: .fiveHour, limit: 12_000, used: 4_990, remaining: 7_009, resetAt: nil),
                LimitWindow(kind: .weekly, limit: 60_000, used: 4_990, remaining: 55_009, resetAt: nil),
            ],
            fetchedAt: Date(timeIntervalSince1970: 1_797_600_000)
        )
    }

    private static func answerWithSample(_ token: String) async throws -> ProviderSnapshot {
        sample
    }
}

/// The timer of a provider. Remembers every wait it is asked for, as the schedule rules decided it,
/// and waits `speedUp` times less than that. The wait itself is the real one, so a request still
/// starts the way it does in the app: from the task of the timer.
@MainActor
final class RecordingScheduler: RefreshScheduling {
    private let base = RefreshScheduler()
    private let speedUp: Double
    /// Every wait asked for so far, before it was shortened.
    private(set) var requestedDelays: [Duration] = []

    init(speedUp: Double = 1_000) {
        self.speedUp = speedUp
    }

    func cancel() {
        base.cancel()
    }

    func schedule(after delay: Duration, action: @escaping @MainActor () async -> Void) {
        requestedDelays.append(delay)
        base.schedule(after: delay / speedUp, action: action)
    }
}

/// Holds requests back until the test lets them go.
@MainActor
final class Gate {
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false
    /// Requests that have reached the gate.
    private(set) var arrived = 0

    func wait() async {
        arrived += 1
        guard !isOpen else { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func open() {
        isOpen = true
        for waiter in waiters { waiter.resume() }
        waiters.removeAll()
    }
}

/// Waits until the condition holds, or the time is up; the caller checks the condition afterwards.
func waitUntil(timeout: Duration = .seconds(3), _ condition: @MainActor () -> Bool) async {
    let clock = SuspendingClock()
    let deadline = clock.now + timeout
    while !condition(), clock.now < deadline {
        try? await clock.sleep(for: .milliseconds(10))
    }
}
