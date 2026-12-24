import AppKit
import ApplicationServices
import ScreenCaptureKit
import QuartzCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var controls = Controls()
    private lazy var overlay = Overlay()
    private let reader = DockReader()
    private var generation = 0
    private var lastRow: DockRow?
    private var apps = [Focus]()
    private var front: Focus?
    private var palettes = [Palette]()
    private var detectedInset: CGFloat?
    private var lastSample: TimeInterval = -.infinity
    private var lastPermissionCheck: TimeInterval = -.infinity
    private var authorized = false
    private var edge: Edge = .bottom
    private var lastSettingsCheck: TimeInterval = -.infinity
    private var lastTileSize: Int?
    private var firstRun = true
    private var sleeping = false
    private var screens = [CGRect]()
    private var running = [String: String]()
    private var pid: pid_t = 0
    private var forceDiscovery = true
    private var reading = false
    private var sampling = false
    private var retry = false
    private var link: CADisplayLink?
    private var previousPointer = CGPoint.zero
    private var fastUntil = 0.0
    private var nextRead = 0.0
    private var lastMove = 0.0
    private var clock: Double { ProcessInfo.processInfo.systemUptime }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controls.changed = { [weak self] in self?.reset() }
        controls.model.changed = { [weak self] in
            self?.draw(restyle: true)
            self?.lastSample = -.infinity
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(sleep), name: event, object: nil)
        }
        for event in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(wake), name: event, object: nil)
        }
        for event in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(appsChanged), name: event, object: nil)
        }
        workspace.addObserver(self, selector: #selector(focusChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(reset), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reset),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let timer = Timer(timeInterval: 1.0 / 30, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        tick()
        if authorized && UserDefaults.standard.string(forKey: "settingsVersion") != "1.1" {
            openSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if authorized { openSettings() } else { controls.showSetup() }
        return true
    }

    private func openSettings() {
        controls.showPreferences()
        UserDefaults.standard.set("1.1", forKey: "settingsVersion")
    }

    @objc private func sleep() { sleeping = true; reset() }
    @objc private func wake() { sleeping = false; reset() }
    @objc private func appsChanged() { forceDiscovery = true; lastSettingsCheck = -.infinity; nextRead = 0 }

    @objc private func focusChanged() {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        let active = Focus(path: app.bundleURL?.standardizedFileURL.path, bundleID: app.bundleIdentifier)
        if front != active { front = active; draw(restyle: true) }
    }

    @objc private func reset() {
        generation += 1
        link?.invalidate()
        link = nil
        fastUntil = 0
        overlay.hide()
        lastRow = nil
        detectedInset = nil
        palettes = []
        apps = []
        lastPermissionCheck = -.infinity
        lastSample = -.infinity
        appsChanged()
    }

    private func refreshEnvironment() {
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.dock")
        let orientation = Edge(rawValue: prefs?["orientation"] as? String ?? "") ?? .bottom
        let size = prefs?["tilesize"] as? Int
        let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier ?? 0
        if edge != orientation || lastTileSize != size || pid != dockPID { reset() }
        edge = orientation
        lastTileSize = size
        pid = dockPID
        let height = NSScreen.screens.first?.frame.height ?? 0
        screens = NSScreen.screens.map {
            CGRect(x: $0.frame.minX, y: height - $0.frame.maxY, width: $0.frame.width, height: $0.frame.height)
        }
        running.removeAll(keepingCapacity: true)
        for app in NSWorkspace.shared.runningApplications {
            if let path = app.bundleURL?.standardizedFileURL.path { running[path] = app.bundleIdentifier ?? "" }
        }
        focusChanged()
        lastSettingsCheck = clock
    }

    @objc private func tick() {
        if sleeping || controls.paused {
            controls.report("일시 정지됨")
            return
        }
        let now = clock
        if now - lastPermissionCheck > 1 {
            let ax = AXIsProcessTrusted(), screen = CGPreflightScreenCaptureAccess()
            let wasAuthorized = authorized
            authorized = ax && screen
            if !authorized {
                if wasAuthorized { reset() }
                controls.report(ax ? "화면 기록 권한 필요" : "손쉬운 사용 권한 필요")
                if firstRun { controls.showSetup() }
            }
            controls.refresh(ax: ax, screen: screen)
            firstRun = false
            lastPermissionCheck = now
        }
        guard authorized else { return }
        if now - lastSettingsCheck > 2 { refreshEnvironment() }
        guard pid > 0, let primary = screens.first else {
            controls.report("Dock을 기다리는 중")
            return
        }

        let pointer = NSEvent.mouseLocation
        let cursor = CGPoint(x: pointer.x, y: primary.height - pointer.y)
        if cursor != previousPointer {
            previousPointer = cursor
            if let index = screens.firstIndex(where: { edge.strip(on: $0, icons: [$0]).insetBy(dx: -145, dy: -145).contains(cursor) }) {
                fastUntil = now + 0.36
                if link == nil, let screen = NSScreen.screens.dropFirst(index).first {
                    let display = screen.displayLink(target: self, selector: #selector(frame))
                    display.add(to: .main, forMode: .common)
                    link = display
                    requestPositions()
                }
            }
        }
        if now >= fastUntil {
            link?.invalidate()
            link = nil
        }
        if link == nil && now >= nextRead { requestPositions() }
        if let row = lastRow, now - lastMove > 0.07, now - lastSample > 1.5 { sample(row) }
    }

    @objc private func frame() {
        if clock < fastUntil { requestPositions() }
    }

    private func requestPositions() {
        guard !reading, authorized, !sleeping, !controls.paused else { return }
        reading = true
        let revision = generation
        let force = forceDiscovery
        forceDiscovery = false
        nextRead = clock + 0.35
        Task(priority: .userInitiated) {
            defer { reading = false }
            let result = await reader.read(pid: pid, screens: screens, edge: edge, running: running, force: force)
            guard revision == generation else { return }
            switch result {
            case .visible(let row, let identities):
                retry = false
                if let previous = lastRow, previous.screen != row.screen { reset(); return }
                let newApps = apps != identities
                let moved = row != lastRow
                if newApps {
                    apps = identities
                    palettes = []
                    lastSample = -.infinity
                }
                lastRow = row
                if moved {
                    lastMove = clock
                    if !newApps { draw(restyle: false) }
                }
                if palettes.isEmpty && clock - lastSample > 0.6 { sample(row) }
            case .hidden, .unavailable:
                if case .unavailable = result, !retry { retry = true; nextRead = 0; return }
                overlay.hide()
                if lastRow != nil { generation += 1; lastRow = nil; palettes = []; apps = [] }
                nextRead = clock + 0.22
                if case .hidden = result { controls.report("Dock이 숨겨져 있습니다") }
                else { controls.report("Dock 아이콘을 찾는 중") }
            }
        }
    }

    private func draw(restyle: Bool) {
        guard let row = lastRow, let native = detectedInset, palettes.count == apps.count else { return }
        overlay.show(row: row, native: native, options: controls.model.options, palettes: palettes,
                     apps: apps, front: front, restyle: restyle)
    }

    // Never put a screenshot or pixel processing in the position-update path.
    private func sample(_ row: DockRow) {
        guard !sampling else { return }
        sampling = true
        lastSample = clock
        let revision = generation, identities = apps, old = palettes
        let options = controls.model.options, native = detectedInset
        Task {
            defer { sampling = false }
            do {
                let image = try await SCScreenshotManager.captureImage(in: row.strip)
                guard revision == generation, identities == apps else { return }
                let result = await Task.detached(priority: .utility) { () -> (Double, [Palette])? in
                    guard let pixels = Samples(image: image, rect: row.strip) else { return nil }
                    let depth = native ?? pixels.nativeInset(for: row) ?? 8
                    return (depth, pixels.palette(row: row, native: depth, inset: options.inset(from: depth), previous: old))
                }.value
                guard revision == generation, identities == apps else { return }
                guard let (depth, colors) = result else { throw CocoaError(.fileReadCorruptFile) }
                if row != lastRow && !palettes.isEmpty { lastSample = -.infinity; return }
                detectedInset = depth
                if controls.model.native != depth { controls.model.native = depth }
                palettes = colors
                draw(restyle: true)
                controls.report("자동 대비 적용 중 · 앱 \(colors.count)개")
            } catch {
                guard revision == generation else { return }
                controls.report("밝기 측정 실패 · 권한 확인 필요")
            }
        }
    }
}

@main
enum MacDockDots {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
