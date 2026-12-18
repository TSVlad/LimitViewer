import Foundation

/// Wire format of `GET /api/monitor/usage/quota/limit`, and its conversion into a snapshot.
nonisolated enum ZAIResponse {
    /// `unit` of the five-hour window.
    static let fiveHourUnit = 3
    /// `unit` of the weekly window.
    static let weeklyUnit = 6
    /// Only windows of this type are credits.
    static let creditLimitType = "CREDIT_LIMIT"

    private struct Root: Decodable {
        let code: Int?
        let msg: String?
        let success: Bool?
        let data: Payload?
    }

    private struct Payload: Decodable {
        let limits: [Failable<Limit>]?
        let level: String?
    }

    private struct Limit: Decodable {
        let type: String?
        let unit: Int?
        let usage: Double?
        let currentValue: Double?
        let remaining: Double?
        let nextResetTime: Double?
    }

    /// Decodes to nil instead of failing the whole array when one element does not parse.
    private struct Failable<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: Decoder) throws {
            value = try? Value(from: decoder)
        }
    }

    /// Converts an HTTP response into a snapshot, or throws the matching `ProviderError`.
    static func makeSnapshot(from data: Data, httpStatus: Int, now: Date) throws -> ProviderSnapshot {
        guard (200..<300).contains(httpStatus) else {
            if httpStatus == 401 || httpStatus == 403 { throw ProviderError.unauthorized }
            throw ProviderError.serverError(status: httpStatus)
        }

        let root: Root
        do {
            root = try JSONDecoder().decode(Root.self, from: data)
        } catch {
            throw ProviderError.unexpectedResponse
        }

        let code = root.code
        guard root.success == true, code == 200 else {
            // z.ai answers HTTP 200 and reports the real status in the body:
            // an invalid token comes back as code 401, "token expired or incorrect".
            if code == 401 || code == 403 { throw ProviderError.unauthorized }
            throw ProviderError.apiError(code: code ?? 0, message: root.msg ?? "")
        }

        var windowsByKind: [LimitWindowKind: LimitWindow] = [:]
        for limit in root.data?.limits ?? [] {
            guard let limit = limit.value, let window = makeWindow(limit) else { continue }
            // The first window of a kind wins.
            if windowsByKind[window.kind] == nil { windowsByKind[window.kind] = window }
        }
        let windows = LimitWindowKind.displayOrder.compactMap { windowsByKind[$0] }
        guard !windows.isEmpty else { throw ProviderError.noWindows }

        return ProviderSnapshot(planLevel: root.data?.level ?? "", windows: windows, fetchedAt: now)
    }

    private static func makeWindow(_ limit: Limit) -> LimitWindow? {
        guard limit.type == creditLimitType,
              let unit = limit.unit,
              let usage = credits(limit.usage),
              let used = credits(limit.currentValue),
              let remaining = credits(limit.remaining)
        else { return nil }

        let kind: LimitWindowKind
        switch unit {
        case fiveHourUnit: kind = .fiveHour
        case weeklyUnit: kind = .weekly
        default: return nil
        }

        let resetAt = limit.nextResetTime.flatMap(resetDate)
        return LimitWindow(kind: kind, limit: usage, used: used, remaining: remaining, resetAt: resetAt)
    }

    /// Largest amount of credits a window can hold: the whole numbers a `Double` keeps exact end here.
    private static let largestCreditCount: Double = 9_007_199_254_740_992

    /// Credits as a whole number. Nil when there is no number or it is not an amount a window can hold:
    /// converting such a number crashes, so its record counts as unsuitable.
    private static func credits(_ value: Double?) -> Int? {
        guard let rounded = value?.rounded(), rounded.isFinite, rounded.magnitude < largestCreditCount else { return nil }
        return Int(rounded)
    }

    /// The reset moment. Nil when the number is not a moment of the calendar.
    private static func resetDate(_ milliseconds: Double) -> Date? {
        guard milliseconds.isFinite else { return nil }
        // The API reports Unix time in milliseconds.
        let date = Date(timeIntervalSince1970: milliseconds / 1000)
        return (Date.distantPast..<Date.distantFuture).contains(date) ? date : nil
    }
}
