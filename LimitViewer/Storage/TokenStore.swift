import Foundation
import Security

/// Where the provider tokens live.
nonisolated protocol TokenStoring: Sendable {
    /// The stored token, or nil when there is none.
    func token(for providerID: String) async throws -> String?
    func setToken(_ token: String, for providerID: String) async throws
    func deleteToken(for providerID: String) async throws
}

/// Keeps the provider tokens in the login keychain, one item per provider.
/// The token is never written to `UserDefaults` or to a file.
nonisolated struct TokenStore: TokenStoring {
    enum Failure: Error {
        /// The keychain refused the operation.
        case keychain(OSStatus)
        /// The stored item is not text.
        case unexpectedData

        /// Text shown to the user, in the strings of the interface language. The status code stays in the text:
        /// it is what tells the refusals apart.
        func message(bundle: Bundle) -> String {
            switch self {
            case .keychain(let status):
                String(format: String(localized: "Keychain error (code %d)", bundle: bundle), status)
            case .unexpectedData:
                String(localized: "The stored token is not text", bundle: bundle)
            }
        }
    }

    /// Default keychain service: the bundle identifier, so that each installation keeps to itself.
    static var defaultService: String {
        (Bundle.main.bundleIdentifier ?? "LimitViewer") + ".provider-token"
    }

    private let service: String

    init(service: String = TokenStore.defaultService) {
        self.service = service
    }

    /// The stored token, or nil when there is none.
    @concurrent
    func token(for providerID: String) async throws -> String? {
        var query = baseQuery(for: providerID)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data, let token = String(data: data, encoding: .utf8) else {
                throw Failure.unexpectedData
            }
            return token
        case errSecItemNotFound:
            return nil
        default:
            throw Failure.keychain(status)
        }
    }

    @concurrent
    func setToken(_ token: String, for providerID: String) async throws {
        let data = Data(token.utf8)
        let query = baseQuery(for: providerID)

        let updateStatus = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw Failure.keychain(updateStatus) }

        var insertion = query
        insertion[kSecValueData as String] = data
        let addStatus = SecItemAdd(insertion as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw Failure.keychain(addStatus) }
    }

    /// Removes the token. Removing a token that is already gone is not an error.
    @concurrent
    func deleteToken(for providerID: String) async throws {
        let status = SecItemDelete(baseQuery(for: providerID) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw Failure.keychain(status)
        }
    }

    private func baseQuery(for providerID: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: providerID,
        ]
    }
}
