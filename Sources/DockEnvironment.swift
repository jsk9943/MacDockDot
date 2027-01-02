import AppKit

@MainActor
struct DockEnvironment {
    private struct Display: Equatable {
        let number: NSNumber?
        let frame: CGRect
        let scale: CGFloat
    }

    private var displays = [Display]()
    private(set) var nativeEnabled = true
    private(set) var edge: Edge = .bottom
    private(set) var pid: pid_t = 0
    private(set) var screens = [CGRect]()
    private(set) var running = [String: String]()
    private(set) var magnification = false
    private(set) var reduceMotion = false
    private var tileSize: Int?
    private var lastSettingsCheck = -Double.infinity
    private var lastAppCheck = -Double.infinity

    mutating func invalidate() {
        lastSettingsCheck = -.infinity
        lastAppCheck = -.infinity
    }

    // A launch or quit normally supplies the exact path. Reconcile periodically
    // for missed events, multiple instances and apps without a URL.
    mutating func appsChanged(_ event: Notification, app: NSRunningApplication?) {
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if app?.bundleIdentifier == DockAccess.bundleID { lastSettingsCheck = -.infinity }
        guard event.name != NSWorkspace.willLaunchApplicationNotification else { return }
        guard let app, let path = app.bundleURL?.standardizedFileURL.path else {
            lastAppCheck = -.infinity
            return
        }
        if event.name == NSWorkspace.didTerminateApplicationNotification {
            running.removeValue(forKey: path)
        } else {
            running[path] = app.bundleIdentifier ?? ""
        }
    }

    mutating func refreshApps(at now: Double) {
        guard now - lastAppCheck >= 60 else { return }
        running.removeAll(keepingCapacity: true)
        for app in NSWorkspace.shared.runningApplications {
            if let path = app.bundleURL?.standardizedFileURL.path { running[path] = app.bundleIdentifier ?? "" }
        }
        lastAppCheck = now
    }

    func needsSettingsCheck(at now: Double) -> Bool { now - lastSettingsCheck >= 4 }

    // Return whether previously measured geometry is invalid.
    mutating func refreshSettings(at now: Double) -> Bool {
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.dock")
        magnification = prefs?["magnification"] as? Bool ?? false
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let orientation = Edge(rawValue: prefs?["orientation"] as? String ?? "") ?? .bottom
        let size = prefs?["tilesize"] as? Int
        let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: DockAccess.bundleID).first?.processIdentifier ?? 0
        let enabled = prefs?["show-process-indicators"] as? Bool ?? true
        let changed = nativeEnabled != enabled || edge != orientation || tileSize != size || pid != dockPID
        nativeEnabled = enabled
        edge = orientation
        tileSize = size
        pid = dockPID
        let height = NSScreen.screens.first?.frame.height ?? 0
        let current = NSScreen.screens.map {
            Display(number: $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                    frame: $0.frame, scale: $0.backingScaleFactor)
        }
        let layoutChanged = current != displays
        if layoutChanged {
            displays = current
            screens = current.map {
                CGRect(x: $0.frame.minX, y: height - $0.frame.maxY, width: $0.frame.width, height: $0.frame.height)
            }
        }
        lastSettingsCheck = now
        return changed || layoutChanged
    }
}
