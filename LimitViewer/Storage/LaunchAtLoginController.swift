import Foundation
import ServiceManagement

/// Reflects and changes the real registration of the app as a login item.
///
/// The switch in settings shows the registration the system reports, not the one that was asked for:
/// when registering fails, the switch returns to its previous position and shows the error.
@MainActor
@Observable
final class LaunchAtLoginController {
    private(set) var isEnabled: Bool
    /// The failure of the last change, if there was one. Kept until a change succeeds.
    private(set) var lastError: Error?

    init() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            lastError = nil
        } catch {
            lastError = error
        }
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    /// The text of the last failure, in the strings of the interface language.
    func errorMessage(bundle: Bundle) -> String? {
        lastError.map { error in
            String(
                format: String(localized: "Could not change the launch at login setting: %@", bundle: bundle),
                error.localizedDescription
            )
        }
    }
}
