import ApplicationServices
import Foundation

enum DockAccess {
    static let bundleID = "com.apple.dock"

    enum State: Equatable {
        case checking, missing, denied, waiting, ready

        var message: String {
            switch self {
            case .checking: return "Dock 접근 확인 중"
            case .missing: return "Dock 접근 권한 필요"
            case .denied: return "Dock 접근 거부됨 · 권한 확인 필요"
            case .waiting: return "Dock 응답을 기다리는 중"
            case .ready: return "Dock 접근 허용됨"
            }
        }

        static func result(_ error: AXError, hasChildren: Bool) -> Self {
            if error == .apiDisabled { return .denied }
            return error == .success && hasChildren ? .ready : .waiting
        }
    }

    // The trust check is advisory. A per-app grant can pass it while the
    // Dock itself rejects AXChildren. Probe only the Dock, off the main thread.
    static func probe(pid: pid_t) -> State {
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock, 0.2)
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(dock, kAXChildrenAttribute as CFString, &value)
        return State.result(error, hasChildren: (value as? [AXUIElement])?.isEmpty == false)
    }

    // The prompt is asynchronous. Always re-check access separately, including
    // when the app returns from Settings with an app-specific grant.
    static func allowed(prompt: Bool = false) -> Bool {
        AXIsProcessTrustedWithOptions(options(prompt: prompt) as CFDictionary)
    }

    static func options(prompt: Bool) -> [String: Any] {
        var options = [String: Any]()
        if prompt {
            options[kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String] = true
        }
        #if HAS_AX_TARGET
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = bundleID
        }
        #endif
        return options
    }

    static let privacy = URL(string: "x-apple.systempreferences:com.apple.preference.security")!
    static let accessibility = URL(string: privacy.absoluteString + "?Privacy_Accessibility")!
    static let screen = URL(string: privacy.absoluteString + "?Privacy_ScreenCapture")!

    static func request(open: (URL) -> Bool, prompt: () -> Void) -> Bool {
        prompt()
        return open(accessibility) || open(privacy)
    }
}

// This preference only controls the guide. Access always depends on live checks.
struct PermissionMonitor {
    static let setupKey = "permissionSetupCompleted"
    static let signingCheckKey = "permissionSigningCheck153Completed"
    private let preferences: UserDefaults
    private(set) var setupCompleted: Bool
    private var signingCheckPending: Bool
    private var presented = false
    private var previousIssue: Issue?

    enum Issue: Equatable {
        case dock, screen
    }

    struct Result {
        let authorized: Bool
        let showGuide: Bool
        let warning: Issue?
        let updateNotice: Issue?
    }

    init(preferences: UserDefaults = .standard,
         version: String? = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) {
        self.preferences = preferences
        if let saved = preferences.object(forKey: Self.setupKey) as? Bool {
            setupCompleted = saved
        } else {
            // Read before Sparkle starts. Older builds only recorded prior launches.
            // Store false on a clean install so "Later" never counts as completion.
            setupCompleted = preferences.bool(forKey: "SUHasLaunchedBefore")
            preferences.set(setupCompleted, forKey: Self.setupKey)
        }

        // A new installation must never qualify on a later launch after setup.
        signingCheckPending = version == "1.5.3" && !preferences.bool(forKey: Self.signingCheckKey)
        if !setupCompleted { finishSigningCheck() }
    }

    private mutating func finishSigningCheck() {
        guard signingCheckPending else { return }
        signingCheckPending = false
        preferences.set(true, forKey: Self.signingCheckKey)
    }

    mutating func check(dock: DockAccess.State, screen: Bool, mode: ColorMode) -> Result {
        let authorized = dock == .ready && (!mode.needsScreen || screen)
        if authorized && !setupCompleted {
            setupCompleted = true
            preferences.set(true, forKey: Self.setupKey)
        }

        let issue: Issue?
        switch dock {
        case .missing, .denied: issue = .dock
        case .ready: issue = authorized ? nil : .screen
        case .checking, .waiting: issue = nil
        }

        // Confirm a missing permission on the next regular poll. Never delay
        // stopping the overlay, and clear the warning on the first good check.
        let warning = previousIssue == issue ? issue : nil
        previousIssue = issue
        let showGuide = !setupCompleted && !presented && issue != nil
        if showGuide { presented = true }

        // Resolve the migration only on success or a confirmed problem.
        // Persist before presenting so choosing Later or quitting cannot repeat it.
        let updateNotice = signingCheckPending ? warning : nil
        if authorized || updateNotice != nil { finishSigningCheck() }
        return Result(authorized: authorized, showGuide: showGuide, warning: warning,
                      updateNotice: updateNotice)
    }
}
