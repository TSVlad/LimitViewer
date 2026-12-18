import Foundation

/// Why a limits request did not produce a snapshot.
nonisolated enum ProviderError: Error, Hashable, Sendable {
    case noConnection
    case timeout
    /// The provider rejected the token: HTTP 401 or 403, or the same code in the response body.
    case unauthorized
    case serverError(status: Int)
    case apiError(code: Int, message: String)
    case unexpectedResponse
    case noWindows

    /// Text shown to the user, in the strings of the interface language.
    func message(bundle: Bundle) -> String {
        switch self {
        case .noConnection:
            String(localized: "No connection to the server", bundle: bundle)
        case .timeout:
            String(localized: "The server did not respond", bundle: bundle)
        case .unauthorized:
            String(localized: "Token rejected — check it in Settings", bundle: bundle)
        case .serverError(let status):
            String(format: String(localized: "Server error (HTTP %d)", bundle: bundle), status)
        case .apiError(let code, let message):
            String(format: String(localized: "API error: %@", bundle: bundle), message.isEmpty ? "\(code)" : message)
        case .unexpectedResponse:
            String(localized: "The server returned an unexpected response", bundle: bundle)
        case .noWindows:
            String(localized: "The server returned no limit data", bundle: bundle)
        }
    }
}
