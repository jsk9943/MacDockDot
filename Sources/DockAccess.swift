import ApplicationServices
import Foundation

enum DockAccess {
    static let bundleID = "com.apple.dock"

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
