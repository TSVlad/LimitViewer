import Foundation
import os

/// Root object of the app: the providers and the stores they share. Created once and handed to the scenes.
@MainActor
@Observable
final class AppModel {
    let settings: SettingsStore
    let launchAtLogin: LaunchAtLoginController
    /// State of every provider.
    let providers: [ProviderState]

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "LimitViewer", category: "App")

    /// `settings` and `tokens` default to the real stores; pass others in tests and previews.
    init(settings: SettingsStore? = nil, tokens: (any TokenStoring)? = nil, providers: [any Provider] = [ZAIProvider()]) {
        let settings = settings ?? SettingsStore()
        let tokens = tokens ?? TokenStore()
        self.settings = settings
        self.launchAtLogin = LaunchAtLoginController()
        self.providers = providers.map { ProviderState(provider: $0, tokens: tokens, settings: settings) }
    }

    func provider(id: String) -> ProviderState? {
        providers.first { $0.id == id }
    }

    /// Reads the tokens and starts the timers. Called once at launch.
    func start() async {
        let chosen = settings.interfaceLanguage
        // With the system language, the one macOS picked for the app is the more telling fact.
        let language = chosen == .system
            ? "\(chosen.rawValue) (\(Bundle.main.preferredLocalizations.joined(separator: ", ")))"
            : chosen.rawValue
        log.info("Started. Interface language: \(language, privacy: .public)")

        await withTaskGroup(of: Void.self) { group in
            for provider in providers {
                group.addTask { await provider.start() }
            }
        }
    }

    // MARK: Interface language

    /// Applied to every scene by `LimitViewerApp`.
    var interfaceLanguage: InterfaceLanguage { settings.interfaceLanguage }

    func setInterfaceLanguage(_ language: InterfaceLanguage) {
        settings.setInterfaceLanguage(language)
    }

    // MARK: Shared interval

    var refreshIntervalMinutes: Int { settings.refreshIntervalMinutes }

    func setRefreshIntervalMinutes(_ minutes: Int) {
        settings.setRefreshIntervalMinutes(minutes)
        for provider in providers { provider.scheduleNext() }
    }

    // MARK: Per-provider interval

    func intervalSettings(for provider: ProviderState) -> ProviderIntervalSettings {
        settings.intervalSettings(for: provider.id)
    }

    func setOverrideEnabled(_ enabled: Bool, for provider: ProviderState) {
        var current = settings.intervalSettings(for: provider.id)
        current.overrideEnabled = enabled
        // The field starts from the shared interval the first time the override is turned on.
        if enabled, current.overrideMinutes == nil {
            current.overrideMinutes = settings.refreshIntervalMinutes
        }
        settings.setIntervalSettings(current, for: provider.id)
        provider.scheduleNext()
    }

    func setOverrideMinutes(_ minutes: Int, for provider: ProviderState) {
        var current = settings.intervalSettings(for: provider.id)
        current.overrideMinutes = RefreshSchedule.clampMinutes(minutes)
        settings.setIntervalSettings(current, for: provider.id)
        provider.scheduleNext()
    }
}
