import Foundation
import Testing
@testable import LimitViewer

/// The table of states: what the status item and the panel show.
@Suite("Provider display state")
struct ProviderDisplayStateTests {
    private let fiveHours = LimitWindow(kind: .fiveHour, limit: 12_000, used: 4_990, remaining: 7_009, resetAt: nil)
    private let week = LimitWindow(kind: .weekly, limit: 60_000, used: 4_990, remaining: 55_009, resetAt: nil)
    /// A fixed moment of receipt: a fresh `.now` on every access would make comparisons fail.
    private let snapshot = ProviderSnapshot(
        planLevel: "pro",
        windows: [
            LimitWindow(kind: .fiveHour, limit: 12_000, used: 4_990, remaining: 7_009, resetAt: nil),
            LimitWindow(kind: .weekly, limit: 60_000, used: 4_990, remaining: 55_009, resetAt: nil),
        ],
        fetchedAt: Date(timeIntervalSince1970: 1_797_600_000)
    )
    private let error = ProviderError.timeout

    @Test func withoutTokenTheItemIsAGaugeAndThePanelAsksForSetup() {
        let state = ProviderDisplayState(hasToken: false, snapshot: nil, lastError: nil, isRefreshing: false)

        #expect(state.statusItem == .gauge)
        #expect(state.panel == .notConfigured)
        #expect(state.tokenStatus == .notSet)
    }

    @Test func whileTheFirstRequestRunsTheItemIsStillAGauge() {
        let state = ProviderDisplayState(hasToken: true, snapshot: nil, lastError: nil, isRefreshing: true)

        #expect(state.statusItem == .gauge)
        #expect(state.panel == .loading)
        #expect(state.tokenStatus == .checking)
    }

    @Test func aFailedFirstRequestShowsAWarningAndTheError() {
        let state = ProviderDisplayState(hasToken: true, snapshot: nil, lastError: error, isRefreshing: false)

        #expect(state.statusItem == .warning)
        #expect(state.panel == .failed(error))
        #expect(state.tokenStatus == .failed(error))
    }

    @Test func aSnapshotShowsTheSharesLeft() {
        let state = ProviderDisplayState(hasToken: true, snapshot: snapshot, lastError: nil, isRefreshing: false)

        #expect(state.statusItem == .values(text: "58% · 92%"))
        #expect(state.panel == .upToDate(snapshot))
        #expect(state.tokenStatus == .accepted(planLevel: "pro"))
    }

    @Test func aFailedRefreshKeepsTheValuesAndAddsAWarning() {
        let state = ProviderDisplayState(hasToken: true, snapshot: snapshot, lastError: error, isRefreshing: false)

        #expect(state.statusItem == .warningValues(text: "58% · 92%"))
        #expect(state.panel == .stale(snapshot, error: error))
        #expect(state.tokenStatus == .failed(error))
    }

    @Test func aRefreshOverASnapshotKeepsTheItemAndThePanel() {
        let idle = ProviderDisplayState(hasToken: true, snapshot: snapshot, lastError: nil, isRefreshing: false)
        let busy = ProviderDisplayState(hasToken: true, snapshot: snapshot, lastError: nil, isRefreshing: true)

        // Only the state of the Refresh button depends on the running request.
        #expect(busy.statusItem == idle.statusItem)
        #expect(busy.panel == idle.panel)
        #expect(busy.tokenStatus == .checking)
    }

    @Test(arguments: [
        ([LimitWindowKind.fiveHour], "58%"),
        ([.weekly], "92%"),
        ([.fiveHour, .weekly], "58% · 92%"),
    ])
    func oneValuePerWindow(kinds: [LimitWindowKind], text: String) {
        let windows: [LimitWindow] = kinds.map { kind in
            kind == .fiveHour ? fiveHours : week
        }
        let snapshot = ProviderSnapshot(planLevel: "pro", windows: windows, fetchedAt: Date(timeIntervalSince1970: 1_797_600_000))

        #expect(ProviderDisplayState.percentText(snapshot) == text)
    }
}
