import Foundation
import ServiceManagement

// Always report the state from macOS. A stored Boolean cannot reflect consent
// changes made in System Settings or a registration that failed.
struct LoginItem {
    var status: () -> SMAppService.Status
    var register: () throws -> Void
    var unregister: () throws -> Void

    static let main = LoginItem(
        status: { SMAppService.mainApp.status },
        register: { try SMAppService.mainApp.register() },
        unregister: { try SMAppService.mainApp.unregister() }
    )

    enum Failure: LocalizedError {
        case unavailable, unchanged, temporaryLocation

        var errorDescription: String? {
            switch self {
            case .unavailable: return L("macOS에서 앱을 찾지 못했습니다. 응용 프로그램 폴더에 설치한 앱을 다시 열어 주세요.")
            case .unchanged: return L("로그인 항목 변경을 확인할 수 없습니다. 시스템 설정에서 MacDockDots 항목을 확인하세요.")
            case .temporaryLocation: return L("임시 위치에서는 자동 실행을 설정할 수 없습니다. 앱을 종료하고 MacDockDots.app을 응용 프로그램 폴더에 복사한 뒤 그곳에서 다시 열어 주세요.")
            }
        }
    }

    static func registrationConflict(_ error: Error) -> Bool {
        let failure = error as NSError
        return (failure.domain == NSPOSIXErrorDomain && failure.code == Int(EPERM)) ||
               (failure.domain == SMAppServiceErrorDomain && failure.code == kSMErrorAlreadyRegistered)
    }

    @discardableResult
    func setEnabled(_ enabled: Bool, location: URL = Bundle.main.bundleURL) throws -> SMAppService.Status {
        let before = status()
        if enabled {
            let location = location.resolvingSymlinksInPath()
            if location.pathComponents.contains("AppTranslocation") ||
                location.pathComponents.contains(".build") ||
                location.lastPathComponent == "previous.bundle-backup" ||
                (try? location.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly) == true {
                throw Failure.temporaryLocation
            }
            if before == .enabled || before == .requiresApproval { return before }
            do {
                try register()
            } catch {
                // The system may have already recorded the request. Never remove
                // an existing registration or retry around a consent decision.
                let current = status()
                if current == .enabled || current == .requiresApproval { return current }
                throw error
            }
        } else {
            if before == .notRegistered { return before }
            guard before != .notFound else { throw Failure.unavailable }
            try unregister()
        }
        let after = status()
        if after == .notFound { throw Failure.unavailable }
        if enabled ? (after != .enabled && after != .requiresApproval) : after != .notRegistered {
            throw Failure.unchanged
        }
        return after
    }
}

struct ReinstallSettings {
    let url: URL
    static var current: Self {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Self(url: directory.appendingPathComponent("MacDockDots/reinstall.json"))
    }

    // Do not export login consent or system privacy permissions.
    func prepare(_ options: DotOptions) throws {
        let data = try JSONEncoder().encode(options)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    func restoreIfNeeded(_ preferences: UserDefaults = .standard) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let saved = try JSONDecoder().decode(DotOptions.self, from: Data(contentsOf: url))
        guard (0...100).contains(saved.contrast), (3...10).contains(saved.diameter),
              (-15...15).contains(saved.offset),
              saved.barLength == 0 || DotOptions.barLengths.contains(saved.barLength) else { throw CocoaError(.fileReadCorruptFile) }
        saved.save(to: preferences, missingOnly: true)
        try FileManager.default.removeItem(at: url)
    }

    func clear(_ preferences: UserDefaults = .standard) throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        DotOptions.clear(preferences)
        for key in [LanguageStore.key, PermissionMonitor.setupKey, PermissionMonitor.signingCheckKey,
                    "settingsVersion",
                    "SUEnableAutomaticChecks", "SUAutomaticallyUpdate", "SULastCheckTime",
                    "SUSkippedVersion", "SUHasLaunchedBefore"] {
            preferences.removeObject(forKey: key)
        }
    }

    func prepareRemoval(login: LoginItem, preferences: UserDefaults = .standard) throws {
        // Preserve preferences if macOS declines the login-item change.
        try login.setEnabled(false)
        try clear(preferences)
    }
}

enum PrivacyRepair: String, CaseIterable {
    case dock = "Accessibility"
    case screen = "ScreenCapture"

    var title: String { self == .dock ? L("손쉬운 사용") : L("화면 기록") }
    var arguments: [String] { ["reset", rawValue, "local.macdockdots.app"] }

    // Run only from the explicit, confirmed repair action. Do not use a shell,
    // elevated privileges, or a reset that affects another app or service.
    func reset() throws {
        guard Bundle.main.bundleIdentifier == arguments.last else { throw CocoaError(.executableLoad) }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationReason == .exit && process.terminationStatus == 0 else {
            throw CocoaError(.executableRuntimeMismatch)
        }
    }
}
