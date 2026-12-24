import AppKit
import Sparkle

@main
@MainActor
final class Probe: NSObject, SPUUpdaterDelegate {
    var found: String?
    var finished = false
    var failure: NSError?

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        found = item.versionString
        finished = true
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor check: SPUUpdateCheck, error: Error?) {
        failure = error as NSError?
        finished = true
    }

    static func main() throws {
        _ = NSApplication.shared
        let id = Bundle.main.bundleIdentifier!
        precondition(id.hasPrefix("local.macdockdots.test."))
        defer { UserDefaults.standard.removePersistentDomain(forName: id) }
        if CommandLine.arguments[1] == "settings" {
            let updates = Updates()
            updates.start()
            precondition(updates.canCheck && !updates.automatic && !updates.install)
            updates.setInstall(true)
            precondition(!updates.install)
            updates.setAutomatic(true)
            updates.setInstall(true)
            precondition(updates.automatic && updates.install)
            updates.setAutomatic(false)
            precondition(!updates.automatic && !updates.install && updates.canCheck)
            print("Passed Sparkle defaults, automatic and manual mode switches")
            return
        }

        let probe = Probe()
        let driver = SPUStandardUserDriver(hostBundle: .main, delegate: nil)
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: probe)
        try updater.start()
        updater.checkForUpdateInformation()
        let end = Date(timeIntervalSinceNow: 12)
        while !probe.finished && Date() < end {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        if CommandLine.arguments[1] == "tampered" {
            guard probe.finished, probe.found == nil, let error = probe.failure,
                  error.domain == SUSparkleErrorDomain, error.code == Int(SUError.appcastParseError.rawValue),
                  let cause = error.userInfo[NSUnderlyingErrorKey] as? NSError,
                  cause.domain == SUSparkleErrorDomain, cause.code == Int(SUError.validationError.rawValue) else {
                print("Expected signature failure, got", probe.found ?? "none", probe.failure as Any)
                exit(1)
            }
            print("Passed rejection of modified feed")
            return
        }
        guard probe.finished, probe.found == CommandLine.arguments[1] else {
            if let error = probe.failure { print("Update check:", error.localizedDescription) }
            print("Expected build", CommandLine.arguments[1], "found", probe.found ?? "none")
            exit(1)
        }
        print("Passed signed feed check for build", probe.found!)
    }
}
