import AppKit
import SwiftUI

/// Opens the Settings scene and brings the app to the front.
///
/// A menu bar app is not the active application while its panel is shown, so the app is activated
/// first; otherwise the settings window opens behind other windows.
///
/// The window is opened by the SwiftUI action of the calling view. That action is known to do
/// nothing when it comes from a menu bar panel on some versions of macOS, so the result is checked:
/// when no window has appeared shortly after, the same action is sent from a view of its own,
/// which does not depend on where the request came from.
@MainActor
final class SettingsOpener {
    static let shared = SettingsOpener()

    /// How long the action gets before the second way is tried.
    private static let gracePeriod = Duration.milliseconds(400)

    /// The off-screen window of the second way. Created only if it was ever needed.
    private var independentHost: NSWindow?

    private init() {}

    func open(_ openSettings: OpenSettingsAction) {
        NSApp.activate()
        let visibleBefore = Set(NSApp.windows.filter(\.isVisible).map(ObjectIdentifier.init))
        openSettings()

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.gracePeriod)
            guard let self, !Self.hasWindowAppeared(since: visibleBefore) else { return }
            self.openFromIndependentView()
        }
    }

    private static func hasWindowAppeared(since visibleBefore: Set<ObjectIdentifier>) -> Bool {
        NSApp.windows.contains { $0.isVisible && !visibleBefore.contains(ObjectIdentifier($0)) }
    }

    private func openFromIndependentView() {
        struct Trigger: View {
            @Environment(\.openSettings) private var openSettings
            var body: some View {
                // Runs as soon as the view is on screen, which `orderFrontRegardless` makes happen.
                Color.clear.task { openSettings() }
            }
        }

        if independentHost == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
            independentHost = window
        }

        // A new content view each time: the action fires when the view appears.
        independentHost?.contentView = NSHostingView(rootView: Trigger())
        independentHost?.orderFrontRegardless()
    }
}
