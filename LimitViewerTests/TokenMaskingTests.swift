import Testing
@testable import LimitViewer

/// How a token may appear in the interface.
@Suite("Token masking")
struct TokenMaskingTests {
    @Test func longTokenShowsOnlyItsLastFourCharacters() {
        #expect(TokenMasking.mask("sk-0123456789abcd.Wxyz") == "••••••••Wxyz")
    }

    @Test(arguments: ["", "a", "abcd"])
    func shortTokenIsHiddenCompletely(token: String) {
        #expect(TokenMasking.mask(token) == "••••••••")
    }

    @Test func maskDoesNotGiveAwayTheLength() {
        let short = "abcdefgh"
        let long = "abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz"

        #expect(TokenMasking.mask(short).count == TokenMasking.mask(long).count)
    }
}
