import Foundation

/// A source of limit data.
///
/// A provider is a self-contained block: its own settings tab, token, timer, status item and panel.
/// Adding one means adding a type that conforms to `Provider` and listing it in `AppModel`.
nonisolated protocol Provider: Sendable {
    /// Stable identifier. Also the key of the provider's token and settings.
    var id: String { get }
    /// Name shown in the panel and in settings.
    var displayName: String { get }
    /// Requests the current limits.
    func fetchLimits(token: String) async throws -> ProviderSnapshot
}
