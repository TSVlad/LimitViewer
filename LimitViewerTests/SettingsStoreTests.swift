import Foundation
import Testing
@testable import LimitViewer

/// Settings and stored snapshots, kept in memory instead of `UserDefaults`.
@Suite("Settings store")
struct SettingsStoreTests {
    @Test func aFreshInstallationRefreshesEveryFiveMinutes() {
        let defaults = MemoryDefaults()
        let store = SettingsStore(defaults: defaults)

        #expect(store.refreshIntervalMinutes == 5)
        #expect(store.effectiveIntervalMinutes(for: "zai") == 5)
    }

    @Test(arguments: [(10, 10), (0, 1), (5_000, 1_440)])
    func sharedIntervalIsClampedAndKept(entered: Int, kept: Int) {
        let defaults = MemoryDefaults()
        SettingsStore(defaults: defaults).setRefreshIntervalMinutes(entered)

        let reopened = SettingsStore(defaults: defaults)
        #expect(reopened.refreshIntervalMinutes == kept)
    }

    @Test func overrideOffKeepsTheSharedInterval() {
        let defaults = MemoryDefaults()
        let store = SettingsStore(defaults: defaults)
        store.setRefreshIntervalMinutes(10)

        // No own interval yet: the shared one is the fallback, also for the field's value.
        #expect(store.intervalSettings(for: "zai") == ProviderIntervalSettings())
        #expect(store.effectiveIntervalMinutes(for: "zai") == 10)

        store.setIntervalSettings(ProviderIntervalSettings(overrideEnabled: false, overrideMinutes: 30), for: "zai")
        #expect(store.effectiveIntervalMinutes(for: "zai") == 10)
    }

    @Test func overrideOnSwitchesToTheProvidersIntervalAndKeepsIt() {
        let defaults = MemoryDefaults()
        let store = SettingsStore(defaults: defaults)
        store.setRefreshIntervalMinutes(10)

        store.setIntervalSettings(ProviderIntervalSettings(overrideEnabled: true, overrideMinutes: 30), for: "zai")
        #expect(store.effectiveIntervalMinutes(for: "zai") == 30)

        // Another provider keeps the shared interval, and the settings survive a relaunch.
        #expect(store.effectiveIntervalMinutes(for: "other") == 10)
        let reopened = SettingsStore(defaults: defaults)
        #expect(reopened.intervalSettings(for: "zai") == ProviderIntervalSettings(overrideEnabled: true, overrideMinutes: 30))
        #expect(reopened.effectiveIntervalMinutes(for: "zai") == 30)
    }

    @Test func theLanguageIsTheSystemsUntilOneIsChosenAndIsKeptAfterwards() {
        let defaults = MemoryDefaults()
        #expect(SettingsStore(defaults: defaults).interfaceLanguage == .system)

        SettingsStore(defaults: defaults).setInterfaceLanguage(.russian)
        #expect(defaults.string(forKey: "settings.interfaceLanguage") == "ru")
        #expect(SettingsStore(defaults: defaults).interfaceLanguage == .russian)

        SettingsStore(defaults: defaults).setInterfaceLanguage(.system)
        #expect(SettingsStore(defaults: defaults).interfaceLanguage == .system)
    }

    @Test(arguments: ["fr", "", "Russian"])
    func aStoredLanguageThisVersionDoesNotKnowIsTheSystems(stored: String) {
        // Left by another version of the app.
        let defaults = MemoryDefaults()
        defaults.set(stored, forKey: "settings.interfaceLanguage")

        #expect(SettingsStore(defaults: defaults).interfaceLanguage == .system)
    }

    @Test func snapshotIsStoredAndForgottenOnRequest() {
        let defaults = MemoryDefaults()
        let store = SettingsStore(defaults: defaults)
        let window = LimitWindow(kind: .weekly, limit: 60_000, used: 4_990, remaining: 55_009, resetAt: nil)
        let snapshot = ProviderSnapshot(planLevel: "pro", windows: [window], fetchedAt: Date(timeIntervalSince1970: 1_797_600_000))

        #expect(store.loadSnapshot(for: "zai") == nil)

        store.saveSnapshot(snapshot, for: "zai")
        #expect(SettingsStore(defaults: defaults).loadSnapshot(for: "zai") == snapshot)

        store.removeSnapshot(for: "zai")
        #expect(store.loadSnapshot(for: "zai") == nil)
    }
}
