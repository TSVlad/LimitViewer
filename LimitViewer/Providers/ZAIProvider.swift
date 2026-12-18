import Foundation

/// z.ai: the credits of the GLM plan, in five-hour and weekly windows.
nonisolated struct ZAIProvider: Provider {
    static let identifier = "zai"
    static let endpoint = URL(string: "https://api.z.ai/api/monitor/usage/quota/limit")!

    let id = Self.identifier
    let displayName = "z.ai"

    /// Keeps nothing on disk: no cookies and no cache.
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    @concurrent
    func fetchLimits(token: String) async throws -> ProviderSnapshot {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let status: Int
        do {
            let (body, response) = try await Self.session.data(for: request)
            data = body
            status = (response as? HTTPURLResponse)?.statusCode ?? 0
        } catch let error as URLError {
            switch error.code {
            case .timedOut: throw ProviderError.timeout
            case .cancelled: throw error
            default: throw ProviderError.noConnection
            }
        }

        return try ZAIResponse.makeSnapshot(from: data, httpStatus: status, now: Date())
    }
}
