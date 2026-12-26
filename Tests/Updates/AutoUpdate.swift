import AppKit
import Sparkle

// The fixture is a separate app. Neither build can change the installed
// MacDockDots preferences, and only the first can request permission.
@main
@MainActor
final class AutoUpdate: NSObject, NSApplicationDelegate, SPUUpdaterDelegate {
    private let bundle = Bundle.main
    private let preferences = UserDefaults.standard
    private var updater: SPUUpdater?
    private var previous = ""
    private var askedDock = false
    private var askedScreen = false
    private var timer: Timer?

    private var directory: URL { bundle.bundleURL.deletingLastPathComponent() }
    private var build: String { bundle.infoDictionary!["CFBundleVersion"] as! String }
    private var permissions: Bool { bundle.infoDictionary!["TestPermissions"] as? Bool == true }

    static func main() {
        let application = NSApplication.shared
        let delegate = AutoUpdate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    private func log(_ message: String) {
        let url = directory.appendingPathComponent("events")
        let file = try! FileHandle(forWritingTo: url)
        defer { try? file.close() }
        file.seekToEndOfFile()
        file.write(Data("build=\(build) pid=\(getpid()) \(message)\n".utf8))
    }

    private func finish(_ result: String) {
        log(result)
        NSApp.terminate(nil)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        precondition(bundle.bundleIdentifier!.hasPrefix("local.macdockdots.test."))
        precondition((bundle.infoDictionary!["SUFeedURL"] as! String).hasPrefix("http://127.0.0.1:"))
        log("started")
        if build == "2" {
            let retained = preferences.string(forKey: "fixture") == bundle.bundleIdentifier
            log("preferenceRetained=\(retained)")
            guard retained else { return finish("FAIL preferences") }
            if permissions {
                let state = access()
                guard state.dock == .ready && state.screen else { return finish("FAIL permissions") }
            }
            return finish("PASS")
        }
        precondition(build == "1")
        if permissions {
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.waitForAccess() }
            }
        } else {
            update()
        }
    }

    private func access() -> (dock: DockAccess.State, screen: Bool) {
        var dock = DockAccess.State.missing
        if DockAccess.allowed(), let pid = NSRunningApplication.runningApplications(
            withBundleIdentifier: DockAccess.bundleID
        ).first?.processIdentifier {
            dock = DockAccess.probe(pid: pid)
        }
        let screen = CGPreflightScreenCaptureAccess()
        let status = "dock=\(dock) screen=\(screen)"
        if previous != status { log(status); previous = status }
        return (dock, screen)
    }

    private func waitForAccess() {
        let state = access()
        if state.dock == .missing && !askedDock {
            askedDock = true
            _ = DockAccess.allowed(prompt: true)
        } else if state.dock == .ready && !state.screen && !askedScreen {
            askedScreen = true
            _ = CGRequestScreenCaptureAccess()
        } else if state.dock == .ready && state.screen {
            timer?.invalidate()
            update()
        }
    }

    private func update() {
        preferences.set(bundle.bundleIdentifier, forKey: "fixture")
        let driver = SPUStandardUserDriver(hostBundle: bundle, delegate: nil)
        let service = SPUUpdater(hostBundle: bundle, applicationBundle: bundle, userDriver: driver, delegate: self)
        updater = service
        do {
            try service.start()
            service.automaticallyChecksForUpdates = true
            service.automaticallyDownloadsUpdates = true
            log("checking in background")
            service.checkForUpdatesInBackground()
        } catch {
            finish("FAIL \(error)")
        }
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        log("found \(item.versionString)")
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock install: @escaping () -> Void) -> Bool {
        log("downloaded, installing and relaunching")
        DispatchQueue.main.async { install() }
        return true
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        finish("FAIL \(error as NSError)")
    }
}
