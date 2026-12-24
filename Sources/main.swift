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
    private var appearance: Appearance?
    private var nativeEnabled = true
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
    private var unavailableSince: Double?
    private var timer: Timer?
    private var mouseMonitor: Any?
    private var lastPointerCheck = -Double.infinity
    private var motion = DockMotion()
    private var budget = ReadBudget()
    private var predictor = DockPredictor()
    private var projection: DockProjection?
    private var magnification = false
    private var policy = TrackingPolicy.current(slowReads: false)
    private var reduceMotion = false
    private var lastFrame = -Double.infinity
    private var link: CADisplayLink?
    private var previousPointer = CGPoint.zero
    private var nextRead = 0.0
    private var lastMove = 0.0
    private var clock: Double { ProcessInfo.processInfo.systemUptime }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try ReinstallSettings.current.restoreIfNeeded()
        } catch {
            controls.showMessage(L("재설치 설정을 복원할 수 없습니다"), L("기존 설정으로 시작합니다. ") + error.localizedDescription)
        }
        controls.changed = { [weak self] in self?.reset(); self?.tick() }
        controls.model.changed = { [weak self] old in
            guard let self else { return }
            let options = self.controls.model.options
            if options.mode != old.mode {
                // Invalidate in-flight AX reads and screenshots before changing permissions.
                self.reset()
                self.controls.model.native = 8
                self.tick()
                if !self.authorized && !self.sleeping && !self.firstRun { self.controls.showSetup() }
            } else {
                self.draw(restyle: true)
                if options.offset != old.offset || options.diameter != old.diameter {
                    self.lastSample = -.infinity
                }
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(colorsChanged),
            name: NSColor.systemColorsDidChangeNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(sleep), name: event, object: nil)
        }
        for event in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(wake), name: event, object: nil)
        }
        for event in [NSWorkspace.willLaunchApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
                      NSWorkspace.didTerminateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(appsChanged), name: event, object: nil)
        }
        workspace.addObserver(self, selector: #selector(focusChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(reset), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reset),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        startTimer()
        tick()
    }

    @objc private func colorsChanged() {
        if controls.model.options.effectiveSource == .accent { draw(restyle: true) }
    }

    private func startTimer() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.04
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func updatePolicy() {
        let updated = TrackingPolicy.current(slowReads: budget.reduced(at: clock))
        if updated != policy {
            policy = updated
            link?.preferredFrameRateRange = frameRateRange
        }
    }

    private var frameRateRange: CAFrameRateRange {
        CAFrameRateRange(minimum: 30, maximum: Float(policy.fps), preferred: Float(policy.fps))
    }

    private func monitorMouse(_ enabled: Bool) {
        if !enabled {
            if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
            mouseMonitor = nil
        } else if mouseMonitor == nil {
            // No keyboard or click events. The slow timer is also a fallback
            // when a movement notification is unavailable.
            mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
                // During tracking the display callback samples the pointer instead.
                if self?.link == nil { self?.checkPointer() }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if authorized { controls.showPreferences() } else { controls.showSetup() }
        return true
    }

    @objc private func sleep() {
        sleeping = true
        timer?.invalidate()
        timer = nil
        reset()
    }

    @objc private func wake() {
        sleeping = false
        reset()
        startTimer()
        tick()
    }

    @objc private func appsChanged(_ event: Notification) {
        let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if let app, app.activationPolicy == .prohibited, app.bundleIdentifier != DockAccess.bundleID { return }
        forceDiscovery = true
        lastSettingsCheck = -.infinity
        nextRead = 0
        guard authorized, !sleeping, !controls.paused, pid > 0 else { return }
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        clearPrediction()
        motion.appEvent(at: clock)
        beginTracking(on: lastRow?.screen ?? screens.first)
    }

    @objc private func focusChanged(_ event: Notification? = nil) {
        let activated = event?.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard let app = activated ?? NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        let active = Focus(path: app.bundleURL?.standardizedFileURL.path, bundleID: app.bundleIdentifier, title: app.localizedName)
        if front != active { front = active; draw(restyle: true) }
    }

    @objc private func reset() {
        generation += 1
        link?.invalidate()
        link = nil
        monitorMouse(false)
        motion = DockMotion()
        predictor = DockPredictor()
        projection = nil
        unavailableSince = nil
        lastFrame = -.infinity
        overlay.hide()
        lastRow = nil
        detectedInset = nil
        appearance = nil
        apps = []
        lastPermissionCheck = -.infinity
        lastSample = -.infinity
        forceDiscovery = true
        lastSettingsCheck = -.infinity
        nextRead = 0
    }

    private func refreshEnvironment() {
        let prefs = UserDefaults.standard.persistentDomain(forName: "com.apple.dock")
        magnification = prefs?["magnification"] as? Bool ?? false
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let orientation = Edge(rawValue: prefs?["orientation"] as? String ?? "") ?? .bottom
        let size = prefs?["tilesize"] as? Int
        let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: DockAccess.bundleID).first?.processIdentifier ?? 0
        let enabled = prefs?["show-process-indicators"] as? Bool ?? true
        if nativeEnabled != enabled || edge != orientation || lastTileSize != size || pid != dockPID { reset() }
        nativeEnabled = enabled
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
        if sleeping {
            controls.report("일시 정지됨")
            return
        }
        let now = clock
        if now - lastPermissionCheck >= (authorized && !controls.needsRefresh ? 4 : 0.95) {
            let dock = controls.checkDock()
            let mode = controls.model.options.mode
            let screen = mode.needsScreen && CGPreflightScreenCaptureAccess()
            let wasAuthorized = authorized
            authorized = dock == .ready && (!mode.needsScreen || screen)
            if !authorized {
                if wasAuthorized { reset() }
                controls.report(dock == .ready ? "화면 기록 권한 필요" : dock.message)
                if firstRun && (dock.needsSetup || dock == .ready) { controls.showSetup() }
            }
            controls.refresh(dock: dock, screen: screen)
            if dock.needsSetup || dock == .ready { firstRun = false }
            lastPermissionCheck = now
        }
        if controls.paused {
            controls.report("일시 정지됨")
            return
        }
        guard authorized else { return }
        updatePolicy()
        if now - lastSettingsCheck >= 4 { refreshEnvironment() }
        monitorMouse(true)
        guard pid > 0, !screens.isEmpty else {
            controls.report("Dock을 기다리는 중")
            return
        }

        if link == nil { checkPointer() }
        if link != nil && !motion.tracking(at: now) { stopTracking() }
        if link == nil && (now >= nextRead || now >= motion.rediscoverAt) { requestPositions() }
        sampleIfNeeded()
    }

    private func checkPointer() {
        let now = clock
        guard authorized, !controls.paused, !sleeping, pid > 0, let primary = screens.first,
              link != nil || now - lastPointerCheck >= 1.0 / 60 else { return }
        lastPointerCheck = now
        let pointer = NSEvent.mouseLocation
        let cursor = CGPoint(x: pointer.x, y: primary.height - pointer.y)
        guard cursor != previousPointer else { return }
        previousPointer = cursor
        guard let screen = screens.first(where: {
            edge.strip(on: $0, icons: [$0]).insetBy(dx: -145, dy: -145).contains(cursor)
        }) else { return }
        motion.pointerMoved(at: now)
        if link == nil { beginTracking(on: screen) }
    }

    private func beginTracking(on rect: CGRect?) {
        if link == nil, let rect, let index = screens.firstIndex(of: rect),
           let screen = NSScreen.screens.dropFirst(index).first {
            let display = screen.displayLink(target: self, selector: #selector(frame))
            display.preferredFrameRateRange = frameRateRange
            display.add(to: .main, forMode: .common)
            link = display
        }
        if !reading && clock - lastFrame >= 0.8 / Double(policy.fps) { requestPositions() }
    }

    private func clearPrediction() {
        predictor = DockPredictor()
        if projection != nil {
            projection = nil
            draw(restyle: false)
        }
    }

    private func stopTracking() {
        clearPrediction()
        link?.invalidate()
        link = nil
        motion.finish()
        lastFrame = -.infinity
    }

    @objc private func frame() {
        let now = clock
        guard motion.tracking(at: now) else {
            stopTracking()
            sampleIfNeeded()
            return
        }
        // Some displays deliver callbacks faster than the preferred range.
        guard now - lastFrame >= 0.8 / Double(policy.fps) else { return }
        checkPointer()
        if !reading { requestPositions() }
    }

    private func sampleIfNeeded() {
        guard controls.model.options.mode.needsScreen, authorized,
              !controls.paused, !sleeping, let row = lastRow,
              !sampling, unavailableSince == nil else { return }
        let now = clock
        if appearance == nil {
            if now - lastSample >= 0.6 { sample(row) }
        } else if link == nil && now - lastMove >= 0.07 && now - lastSample >= policy.sampleInterval {
            sample(row)
        }
    }

    private func requestPositions() {
        guard !reading, authorized, !sleeping, !controls.paused else { return }
        reading = true
        let revision = generation
        let started = clock
        let cursor = previousPointer
        lastFrame = started
        let followUp = motion.needsDiscovery(at: started)
        let force = forceDiscovery || followUp
        let interval = policy.discoveryInterval
        forceDiscovery = false
        nextRead = started + policy.idleInterval
        Task(priority: .userInitiated) {
            defer { reading = false }
            let result = await reader.read(pid: pid, screens: screens, edge: edge, running: running, force: force,
                                           discoveryInterval: interval)
            guard revision == generation else { return }
            if link != nil && !force {
                budget.record(seconds: clock - started, at: clock)
                if budget.reduced(at: clock) && !policy.constrained { updatePolicy() }
            }
            switch result {
            case .visible(let row, let identities):
                unavailableSince = nil
                if let previous = lastRow, previous.screen != row.screen { reset(); return }
                let newApps = apps != identities
                let moved = lastRow.map { row.moved(from: $0) } ?? true
                // Keep lastRow strictly measured for movement detection and sampling.
                // Estimate the age of the geometry from the midpoint of the read.
                let wasProjected = projection != nil
                projection = nil
                let elapsed = clock - started
                if let link, magnification, !reduceMotion, !policy.constrained,
                   !force, !newApps, motion.deadline <= started, elapsed < 0.014 {
                    let lead = link.targetTimestamp - CACurrentMediaTime() + elapsed / 2
                    let estimate = predictor.observe(cursor: cursor, at: started, lead: lead,
                                                     previous: lastRow, current: row)
                    if moved { projection = estimate }
                } else {
                    predictor = DockPredictor()
                }
                if moved || newApps {
                    var previous: [Int?]?
                    if newApps {
                        let indices = Focus.previousIndices(from: apps, to: identities)
                        previous = indices
                        if controls.model.options.mode == .manual {
                            detectedInset = 8
                            appearance = Appearance(ink: .white, patches: Array(repeating: nil, count: identities.count))
                            controls.report("수동 색상 적용 중 · %@", count: identities.count)
                        } else {
                            appearance = appearance?.remapped(indices)
                        }
                        apps = identities
                    }
                    lastRow = row
                    lastMove = clock
                    motion.moved(at: lastMove)
                    lastSample = -.infinity
                    draw(restyle: newApps, previous: previous)
                } else if wasProjected {
                    draw(restyle: false)
                }
                sampleIfNeeded()
            case .hidden, .unavailable:
                clearPrediction()
                if case .unavailable = result {
                    // A disappearing AX item can invalidate one read during reflow.
                    // Retry briefly without blanking every surviving indicator.
                    if unavailableSince == nil { unavailableSince = clock }
                    if let since = unavailableSince, clock - since < 0.18 {
                        nextRead = 0
                        if link == nil, let screen = lastRow?.screen {
                            motion.retry(at: clock)
                            beginTracking(on: screen)
                        }
                        return
                    }
                }
                if case .unavailable = result {
                    stopTracking()
                    _ = controls.checkDock(recheck: true)
                    lastPermissionCheck = -.infinity
                }
                // Keep the short pointer window alive while auto-hide slides
                // the Dock into view. A hidden Dock never triggers a capture.
                overlay.hide()
                if lastRow != nil { generation += 1; lastRow = nil; appearance = nil; apps = [] }
                nextRead = clock + policy.idleInterval
                if case .hidden = result { controls.report("Dock이 숨겨져 있습니다") }
                else { controls.report("Dock 아이콘을 찾는 중") }
            }
        }
    }

    private func draw(restyle: Bool, previous: [Int?]? = nil) {
        guard let row = lastRow, let native = detectedInset, let appearance else { return }
        overlay.show(row: row, native: native, options: controls.model.options, appearance: appearance,
                     apps: apps, front: front, restyle: restyle, previous: previous,
                     projection: projection, bridgeJump: motion.deadline > clock && !reduceMotion)
    }

    // Never put a screenshot or pixel processing in the position-update path.
    private func sample(_ row: DockRow) {
        guard !sampling else { return }
        sampling = true
        lastSample = clock
        let revision = generation, identities = apps, prior = appearance?.ink, cover = nativeEnabled
        let options = controls.model.options, native = detectedInset
        Task {
            defer { sampling = false }
            do {
                guard revision == generation, controls.model.options.mode.needsScreen else { return }
                let image = try await SCScreenshotManager.captureImage(in: row.strip)
                guard revision == generation, identities == apps else { return }
                let result = await Task.detached(priority: .utility) { () -> (Double, Appearance)? in
                    guard let pixels = Samples(image: image, rect: row.strip) else { return nil }
                    let depth = native ?? (cover ? pixels.nativeInset(for: row) : nil) ?? 8
                    return (depth, pixels.appearance(row: row, native: depth, inset: options.inset(from: depth), previous: prior, coverNative: cover))
                }.value
                guard revision == generation, identities == apps else { return }
                guard let (depth, colors) = result else { throw CocoaError(.fileReadCorruptFile) }
                guard row == lastRow, options.offset == controls.model.options.offset,
                      options.diameter == controls.model.options.diameter else {
                    lastSample = -.infinity
                    return
                }
                detectedInset = depth
                if controls.model.native != depth { controls.model.native = depth }
                appearance = colors
                draw(restyle: true)
                controls.report("자동 대비 적용 중 · %@", count: apps.count)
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
