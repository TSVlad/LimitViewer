import Foundation
import Testing
@testable import LimitViewer

/// Conversion of the z.ai usage response into a snapshot.
@Suite("z.ai response")
struct ZAIResponseTests {
    private let now = Date(timeIntervalSince1970: 1_797_600_000)

    /// The response from the task.
    private let sample = Data(
        """
        {
          "code": 200,
          "msg": "Operation successful",
          "data": {
            "limits": [
              {
                "type": "CREDIT_LIMIT",
                "unit": 3,
                "number": 5,
                "usage": 12000,
                "currentValue": 4990,
                "remaining": 7009,
                "percentage": 41,
                "nextResetTime": 1797603054736
              },
              {
                "type": "CREDIT_LIMIT",
                "unit": 6,
                "number": 1,
                "usage": 60000,
                "currentValue": 4990,
                "remaining": 55009,
                "percentage": 8,
                "nextResetTime": 1798138709998
              }
            ],
            "level": "pro"
          },
          "success": true
        }
        """.utf8
    )

    private let fiveHours = #"{"type":"CREDIT_LIMIT","unit":3,"usage":10,"currentValue":5,"remaining":5}"#
    private let weekly = #"{"type":"CREDIT_LIMIT","unit":6,"usage":10,"currentValue":1,"remaining":9}"#

    /// A successful response with the given limits.
    private func response(_ limits: String) -> String {
        #"{"code":200,"success":true,"data":{"limits":[\#(limits)]}}"#
    }

    private func make(_ json: String, httpStatus: Int = 200) throws -> ProviderSnapshot {
        try ZAIResponse.makeSnapshot(from: Data(json.utf8), httpStatus: httpStatus, now: now)
    }

    @Test func sampleGivesBothWindows() throws {
        let snapshot = try ZAIResponse.makeSnapshot(from: sample, httpStatus: 200, now: now)

        #expect(snapshot.planLevel == "pro")
        #expect(snapshot.windows.map(\.kind) == [.fiveHour, .weekly])
        #expect(snapshot.windows.map(\.limit) == [12_000, 60_000])
        #expect(snapshot.windows.map(\.used) == [4_990, 4_990])
        #expect(snapshot.windows.map(\.remaining) == [7_009, 55_009])
        #expect(snapshot.windows.map(\.remainingPercent) == [58, 92])
        #expect(snapshot.fetchedAt == now)
    }

    @Test func resetTimeIsUnixMilliseconds() throws {
        let snapshot = try ZAIResponse.makeSnapshot(from: sample, httpStatus: 200, now: now)

        #expect(snapshot.window(.fiveHour)?.resetAt == Date(timeIntervalSince1970: 1_797_603_054.736))
        #expect(snapshot.window(.weekly)?.resetAt == Date(timeIntervalSince1970: 1_798_138_709.998))
    }

    @Test func windowsAreOrderedFiveHourFirst() throws {
        let snapshot = try make(response("\(weekly),\(fiveHours)"))

        #expect(snapshot.windows.map(\.kind) == [.fiveHour, .weekly])
    }

    @Test(arguments: [
        #"{"type":"TOKENS_LIMIT","unit":3,"usage":100,"currentValue":1,"remaining":99}"#,
        #"{"type":"TIME_LIMIT","unit":3,"usage":16666.7,"currentValue":4.45,"remaining":16662.25}"#,
        #"{"type":"CREDIT_LIMIT","unit":5,"usage":100,"currentValue":1,"remaining":99}"#,
        #"{"type":"CREDIT_LIMIT","usage":100,"currentValue":1,"remaining":99}"#,
        #"{"type":"CREDIT_LIMIT","unit":3,"currentValue":1,"remaining":99}"#,
        #""not an object""#,
    ])
    func limitsOfOtherKindAreIgnored(limit: String) throws {
        let snapshot = try make(response("\(limit),\(fiveHours)"))

        #expect(snapshot.windows.map(\.kind) == [.fiveHour])
    }

    @Test func noSuitableWindowIsAnError() {
        #expect(throws: ProviderError.noWindows) {
            try make(response(#"{"type":"TOKENS_LIMIT","unit":3,"usage":100}"#))
        }
    }

    @Test(arguments: [
        #"{"type":"CREDIT_LIMIT","unit":3,"usage":1e300,"currentValue":5,"remaining":5}"#,
        #"{"type":"CREDIT_LIMIT","unit":3,"usage":10,"currentValue":1e20,"remaining":5}"#,
        #"{"type":"CREDIT_LIMIT","unit":3,"usage":10,"currentValue":5,"remaining":9223372036854775808}"#,
    ])
    func aNumberOfCreditsThatDoesNotFitDropsTheWindow(limit: String) throws {
        // Converting such a number to a whole one crashes; its record counts as unsuitable instead.
        let snapshot = try make(response("\(limit),\(weekly)"))

        #expect(snapshot.windows.map(\.kind) == [.weekly])
        #expect(throws: ProviderError.noWindows) {
            try make(response(limit))
        }
    }

    @Test(arguments: ["1e300", "1e19", "-1e300"])
    func aResetTimeOutsideTheCalendarIsLeftOut(nextResetTime: String) throws {
        // The window stays; only its reset time is gone.
        let limit = #"{"type":"CREDIT_LIMIT","unit":3,"usage":10,"currentValue":5,"remaining":5,"nextResetTime":\#(nextResetTime)}"#
        let snapshot = try make(response(limit))

        #expect(snapshot.windows.map(\.kind) == [.fiveHour])
        #expect(snapshot.window(.fiveHour)?.resetAt == nil)
    }

    /// What z.ai really answers to an invalid token: HTTP 200, with the status in the body.
    @Test func rejectedTokenInBodyIsUnauthorized() {
        #expect(throws: ProviderError.unauthorized) {
            try make(#"{"code":401,"msg":"token expired or incorrect","success":false}"#)
        }
    }

    @Test func http401IsUnauthorized() {
        #expect(throws: ProviderError.unauthorized) {
            try make("{}", httpStatus: 401)
        }
    }

    @Test func otherFailureInBodyKeepsCodeAndMessage() {
        #expect(throws: ProviderError.apiError(code: 500, message: "something went wrong")) {
            try make(#"{"code":500,"msg":"something went wrong","success":false}"#)
        }
    }

    @Test func otherHTTPErrorReportsStatus() {
        #expect(throws: ProviderError.serverError(status: 503)) {
            try make("{}", httpStatus: 503)
        }
    }

    @Test func undecodableBodyIsUnexpectedResponse() {
        #expect(throws: ProviderError.unexpectedResponse) {
            try make("<html>", httpStatus: 200)
        }
    }

    @Test func missingLevelAndResetTimeAreAllowed() throws {
        let snapshot = try make(response(weekly))

        #expect(snapshot.planLevel.isEmpty)
        #expect(snapshot.window(.weekly)?.resetAt == nil)
    }

    @Test func fractionalCreditsAreRounded() throws {
        let snapshot = try make(response(#"{"type":"CREDIT_LIMIT","unit":3,"usage":100.4,"currentValue":19.5,"remaining":80.9}"#))
        let window = try #require(snapshot.windows.first)

        #expect(window.limit == 100)
        #expect(window.used == 20)
        #expect(window.remaining == 81)
    }
}
