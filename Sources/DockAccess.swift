import ApplicationServices
import Foundation

enum DockAccess {
    static let bundleID = "com.apple.dock"

    enum State: Equatable {
        case checking, missing, denied, waiting, ready

        var needsSetup: Bool { self == .missing || self == .denied }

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
