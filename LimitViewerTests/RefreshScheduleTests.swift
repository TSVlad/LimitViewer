import Foundation
import Testing
@testable import LimitViewer

/// Rules that decide when the next automatic request goes out.
@Suite("Refresh schedule")
struct RefreshScheduleTests {
    private let fiveMinutes = RefreshSchedule.duration(minutes: 5)

    @Test func minutesAreClampedToTheAllowedRange() {
        #expect(RefreshSchedule.clampMinutes(0) == 1)
        #expect(RefreshSchedule.clampMinutes(5) == 5)
        #expect(RefreshSchedule.clampMinutes(1_440) == 1_440)
        #expect(RefreshSchedule.clampMinutes(5_000) == 1_440)
    }

    @Test func sharedIntervalAppliesUnlessTheOverrideIsOn() {
        #expect(RefreshSchedule.effectiveMinutes(general: 10, overrideEnabled: false, overrideMinutes: 30) == 10)
        #expect(RefreshSchedule.effectiveMinutes(general: 10, overrideEnabled: true, overrideMinutes: 30) == 30)
        #expect(RefreshSchedule.effectiveMinutes(general: 10, overrideEnabled: true, overrideMinutes: 0) == 1)
    }

    @Test func retryDelayGrowsAndStopsAtTheInterval() {
        // Delays after 0, 1, 2, 3, 4 and 5 failures in a row.
        let expected: [Duration] = [.seconds(300), .seconds(60), .seconds(120), .seconds(240), .seconds(300), .seconds(300)]

        for (failures, delay) in expected.enumerated() {
            #expect(RefreshSchedule.delay(afterFailures: failures, interval: fiveMinutes) == delay, "after \(failures) failures")
        }
    }

    @Test func retryNeverOutlastsAShortInterval() {
        let oneMinute = RefreshSchedule.duration(minutes: 1)

        for failures in 1...20 {
            #expect(RefreshSchedule.delay(afterFailures: failures, interval: oneMinute) == oneMinute)
        }
    }

    @Test func delayStaysWithinOneMinuteAndTheInterval() {
        for minutes in [1, 3, 7, 60, 1_440] {
            let interval = RefreshSchedule.duration(minutes: minutes)
            for failures in 1...40 {
                let delay = RefreshSchedule.delay(afterFailures: failures, interval: interval)
                #expect(delay <= interval)
                #expect(delay >= RefreshSchedule.firstRetryDelay)
            }
        }
    }
}
