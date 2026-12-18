import Foundation

/// Masks a token for display.
nonisolated enum TokenMasking {
    /// Characters shown at the end, to tell one token from another.
    private static let visibleTail = 4
    /// Fixed, so that the mask does not give away the length of the token.
    private static let bulletCount = 8

    /// "••••••••abCd". A token of four characters or less is hidden completely.
    static func mask(_ token: String) -> String {
        let bullets = String(repeating: "•", count: bulletCount)
        guard token.count > visibleTail else { return bullets }
        return bullets + String(token.suffix(visibleTail))
    }
}
