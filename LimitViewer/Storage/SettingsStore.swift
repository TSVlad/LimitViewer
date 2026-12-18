import Foundation

/// Refresh interval settings of one provider.
nonisolated struct ProviderIntervalSettings: Codable, Hashable, Sendable {
    /// Whether the provider uses its own interval instead of the shared one.
    var overrideEnabled = false
    /// The provider's own interval, in minutes. Nil until set for the first time.
    var overrideMinutes: Int?
}

/// General and per-provider settings, and the stored snapshots. Kept in `UserDefaults`.
/// The token is never stored here: it lives in `TokenStore`.
@MainActor
@Observable
final class SettingsStore {
    /// Shared refresh interval in minutes, always within `RefreshSchedule.range`.
    private(set) var refreshIntervalMinutes: Int
    /// Interval settings by provider identifier. Providers without settings are absent.
    private(set) var providerSettings: [String: ProviderIntervalSettings]
    /// Language of the interface. The system's until the user chooses one.
    private(set) var interfaceLanguage: InterfaceLanguage

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let stored = defaults.object(forKey: Self.sharedIntervalKey) as? Int {
            refreshIntervalMinutes = RefreshSchedule.clampMinutes(stored)
        } else {
            refreshIntervalMinutes = RefreshSchedule.defaultMinutes
        }

        if let data = defaults.data(forKey: Self.providerSettingsKey),
           let stored = try? JSONDecoder().decode([String: ProviderIntervalSettings].self, from: data) {
            providerSettings = stored
        } else {
            providerSettings = [:]
        }

        // Stored as the raw value. Anything else, including a language this version does not know, is the system's.
        interfaceLanguage = InterfaceLanguage(rawValue: defaults.string(forKey: Self.interfaceLanguageKey) ?? "") ?? .system
    }

    // MARK: Interface language

    func setInterfaceLanguage(_ language: InterfaceLanguage) {
        interfaceLanguage = language
        defaults.set(language.rawValue, forKey: Self.interfaceLanguageKey)
    }

    // MARK: Shared interval

    func setRefreshIntervalMinutes(_ minutes: Int) {
        refreshIntervalMinutes = RefreshSchedule.clampMinutes(minutes)
        defaults.set(refreshIntervalMinutes, forKey: Self.sharedIntervalKey)
    }

    // MARK: Per-provider interval

    func intervalSettings(for providerID: String) -> ProviderIntervalSettings {
        providerSettings[providerID] ?? ProviderIntervalSettings()
    }

    func setIntervalSettings(_ settings: ProviderIntervalSettings, for providerID: String) {
        providerSettings[providerID] = settings
        if let data = try? JSONEncoder().encode(providerSettings) {
            defaults.set(data, forKey: Self.providerSettingsKey)
        }
    }

    /// Minutes the provider's timer runs with.
    func effectiveIntervalMinutes(for providerID: String) -> Int {
        let settings = intervalSettings(for: providerID)
        return RefreshSchedule.effectiveMinutes(
            general: refreshIntervalMinutes,
            overrideEnabled: settings.overrideEnabled,
            overrideMinutes: settings.overrideMinutes ?? refreshIntervalMinutes
        )
    }

    // MARK: Stored snapshots

    /// The last snapshot received from the provider, if it was stored.
    func loadSnapshot(for providerID: String) -> ProviderSnapshot? {
        guard let data = defaults.data(forKey: snapshotKey(providerID)) else { return nil }
        return try? JSONDecoder().decode(ProviderSnapshot.self, from: data)
    }

    func saveSnapshot(_ snapshot: ProviderSnapshot, for providerID: String) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: snapshotKey(providerID))
        }
    }

    func removeSnapshot(for providerID: String) {
        defaults.removeObject(forKey: snapshotKey(providerID))
    }

    private static let interfaceLanguageKey = "settings.interfaceLanguage"
    private static let sharedIntervalKey = "settings.refreshIntervalMinutes"
    private static let providerSettingsKey = "settings.providers"

    private func snapshotKey(_ providerID: String) -> String { "snapshot.\(providerID)" }
}
