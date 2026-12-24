import AppKit
import Combine
import Sparkle

@MainActor
final class Updates: NSObject, ObservableObject, @preconcurrency SPUStandardUserDriverDelegate, NSMenuItemValidation {
    static let releases = URL(string: "https://github.com/jsk9943/MacDockDot/releases")!
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self
    )
    @Published private(set) var canCheck = false
    @Published private(set) var automatic = false
    @Published private(set) var install = false
    @Published private(set) var lastCheck: Date?
    @Published private(set) var available: String?
    var reminder: (String?) -> Void = { _ in }

    func start() {
        controller.startUpdater()
        // Sparkle owns both preferences and its schedule, including changes
        // made in its own update dialog.
        let updater = controller.updater
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
        updater.publisher(for: \.automaticallyDownloadsUpdates).assign(to: &$install)
        updater.publisher(for: \.lastUpdateCheckDate).assign(to: &$lastCheck)
    }

    func setAutomatic(_ enabled: Bool) {
        if !enabled { controller.updater.automaticallyDownloadsUpdates = false }
        controller.updater.automaticallyChecksForUpdates = enabled
    }

    func setInstall(_ enabled: Bool) {
        guard automatic else { return }
        controller.updater.automaticallyDownloadsUpdates = enabled
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool { canCheck }

    @objc func check() {
        guard canCheck else { return }
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    // Accessory apps have no Dock tile. Keep a visible way to bring an
    // unattended scheduled update back to the foreground.
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool,
                                                   forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        available = update.displayVersionString
        if !state.userInitiated { reminder(available) }
    }

    func standardUserDriverWillFinishUpdateSession() {
        available = nil
        reminder(nil)
    }
}
