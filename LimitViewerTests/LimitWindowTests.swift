import Foundation
import Testing
@testable import LimitViewer

/// Share of the credits left in a limit window.
@Suite("Limit window")
struct LimitWindowTests {
    private func window(limit: Int, used: Int, remaining: Int) -> LimitWindow {
        LimitWindow(kind: .fiveHour, limit: limit, used: used, remaining: remaining, resetAt: nil)
    }

    @Test func shareLeftIsRoundedToTheNearestPercent() {
        // 7009 of 12000 is 58.4%, 55009 of 60000 is 91.7%.
        #expect(window(limit: 12_000, used: 4_990, remaining: 7_009).remainingPercent == 58)
        #expect(window(limit: 60_000, used: 4_990, remaining: 55_009).remainingPercent == 92)
    }

    @Test func nothingIsLeftWithoutALimitOrCredits() {
        #expect(window(limit: 0, used: 0, remaining: 0).remainingPercent == 0)
        #expect(window(limit: 100, used: 100, remaining: 0).remainingPercent == 0)
        #expect(window(limit: 100, used: 110, remaining: -10).remainingPercent == 0)
    }

    @Test func shareNeverExceedsTheWhole() {
        #expect(window(limit: 100, used: 0, remaining: 150).remainingPercent == 100)
    }

    @Test func snapshotFindsAWindowByKind() {
        let fiveHours = LimitWindow(kind: .fiveHour, limit: 100, used: 1, remaining: 99, resetAt: nil)
        let snapshot = ProviderSnapshot(planLevel: "", windows: [fiveHours], fetchedAt: .now)

        #expect(snapshot.window(.fiveHour) == fiveHours)
        #expect(snapshot.window(.weekly) == nil)
    }

    @Test func snapshotSurvivesStorageRoundTrip() throws {
        let fiveHours = LimitWindow(kind: .fiveHour, limit: 100, used: 1, remaining: 99, resetAt: Date(timeIntervalSince1970: 1_797_603_054))
        let snapshot = ProviderSnapshot(planLevel: "pro", windows: [fiveHours], fetchedAt: Date(timeIntervalSince1970: 1_797_600_000))

        let data = try JSONEncoder().encode(snapshot)
        let restored = try JSONDecoder().decode(ProviderSnapshot.self, from: data)

        #expect(restored == snapshot)
    }
}
