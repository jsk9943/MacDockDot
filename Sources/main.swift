import AppKit
import ApplicationServices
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
    private var environment = DockEnvironment()
    private let tracker = DockTracker()
    private let sampler = ContrastSampler()
    private var detectedInset: CGFloat?
    private var lastPermissionCheck: TimeInterval = -.infinity
    private var authorized = false
    private var permissions = PermissionMonitor()
    private var sleeping = false
    private var forceDiscovery = true
    private var reading = false
    private var unavailableSince: Double?
    private var timer: Timer?
    private var predictor = DockPredictor()
    private var projection: DockProjection?
    private var nextRead = 0.0
    private var clock: Double { ProcessInfo.processInfo.systemUptime }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try ReinstallSettings.current.restoreIfNeeded()
        } catch {
            controls.showMessage(L("재설치 설정을 복원할 수 없습니다"), L("기존 설정으로 시작합니다. ") + error.localizedDescription)
        }
        tracker.onRead = { [weak self] in self?.requestPositions() }
        tracker.onStop = { [weak self] in
            self?.clearPrediction()
            self?.sampleIfNeeded()
        }
        controls.dockReady = { [weak self] in
            self?.lastPermissionCheck = -.infinity
            self?.tick()
        }
        controls.changed = { [weak self] in self?.reload() }
        controls.model.changed = { [weak self] old in
            guard let self else { return }
            let options = self.controls.model.options
            if options.mode != old.mode {
                // Invalidate in-flight AX reads and screenshots before changing permissions.
                self.reset()
                self.controls.model.native = 8
                self.tick()
            } else {
                self.draw(restyle: true)
                if options.offset != old.offset || options.diameter != old.diameter {
                    self.sampler.invalidateBrightness()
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
        workspace.addObserver(self, selector: #selector(reload), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        startTimer()
        tick()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controls.model.flushOptions()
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

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if permissions.setupCompleted { controls.showPreferences() } else { controls.showSetup() }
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
        environment.appsChanged(event, app: app)
        nextRead = 0
        guard authorized, !sleeping, !controls.paused, environment.pid > 0 else { return }
        clearPrediction()
        tracker.motion.appEvent(at: clock)
        tracker.begin(on: lastRow?.screen ?? environment.screens.first)
    }

    @objc private func focusChanged(_ event: Notification? = nil) {
        let activated = event?.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard let app = activated ?? NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        let active = Focus(path: app.bundleURL?.standardizedFileURL.path, bundleID: app.bundleIdentifier, title: app.localizedName)
        if front != active {
            front = active
            draw(restyle: true)
        }
    }

    @objc private func reload() {
        reset()
        tick()
    }

    private func reset() {
        environment.invalidate()
        resetDisplay()
    }

    private func resetDisplay() {
        generation += 1
        tracker.reset()
        sampler.reset()
        unavailableSince = nil
        clearRow()
        lastPermissionCheck = -.infinity
        forceDiscovery = true
        nextRead = 0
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
            let result = permissions.check(dock: dock, screen: screen, mode: mode)
            let wasAuthorized = authorized
            authorized = result.authorized
            controls.setPermissionWarning(result.warning)
            if !authorized {
                if wasAuthorized { reset() }
                if result.warning != nil {
                    controls.report(dock == .ready ? "화면 기록 권한 필요" : dock.message)
                } else {
                    controls.report(dock == .waiting ? dock.message : "권한 확인 중")
                }
                if result.showGuide { controls.showSetup() }
            } else if !wasAuthorized {
                controls.report("준비 중…")
            }
            controls.refresh(dock: dock, screen: screen)
            lastPermissionCheck = now
            if let issue = result.updateNotice {
                controls.showUpdatePermissionNotice(for: issue)
            }
        }
        if controls.paused {
            if authorized { controls.report("일시 정지됨") }
            return
        }
        guard authorized else { return }
        if environment.needsSettingsCheck(at: now) {
            if environment.refreshSettings(at: now) { resetDisplay() }
            focusChanged()
        }
        environment.refreshApps(at: now)
        guard environment.pid > 0, !environment.screens.isEmpty else {
            controls.report("Dock을 기다리는 중")
            return
        }

        tracker.poll(environment, at: now)
        if tracker.link == nil && (now >= nextRead || now >= tracker.motion.rediscoverAt) { requestPositions() }
        // A pending read will sample with fresh geometry when it completes.
        if !reading { sampleIfNeeded() }
    }

    private func clearPrediction() {
        predictor = DockPredictor()
        if projection != nil {
            projection = nil
            draw(restyle: false)
        }
    }

    private func requestPositions() {
        guard !reading, authorized, !sleeping, !controls.paused,
              environment.pid > 0, !environment.screens.isEmpty else { return }
        reading = true
        let revision = generation
        let started = clock
        let cursor = tracker.pointer
        tracker.lastFrame = started
        let followUp = tracker.motion.needsDiscovery(at: started)
        let force = forceDiscovery || followUp
        forceDiscovery = false
        nextRead = started + tracker.motion.idleInterval(at: started, policy: tracker.policy)
        Task(priority: .userInitiated) {
            defer {
                reading = false
                if nextRead == 0 && forceDiscovery { requestPositions() }
            }
            guard revision == generation else { return }
            let result = await reader.read(pid: environment.pid, screens: environment.screens, edge: environment.edge,
                                           running: environment.running, force: force,
                                           discoveryInterval: tracker.policy.discoveryInterval,
                                           menuTransition: tracker.motion.menuTransition(at: started))
            guard revision == generation else { return }
            if tracker.link != nil && !force { tracker.recordRead(seconds: clock - started, at: clock) }
            switch result {
            case .visible(let row, let identities):
                apply(row, apps: identities, cursor: cursor, started: started, forced: force)
            case .hidden:
                hideOverlay()
                controls.report("Dock이 숨겨져 있습니다")
            case .unavailable:
                handleUnavailableDock()
            }
        }
    }

    private func apply(_ row: DockRow, apps identities: [Focus], cursor: CGPoint, started: Double, forced: Bool) {
        unavailableSince = nil
        let switched = lastRow.map { $0.screen != row.screen } ?? false
        let newApps = apps != identities
        let moved = lastRow.map { row.moved(from: $0) } ?? true
        let wasProjected = projection != nil
        if switched { switchDisplay(to: row.screen) }
        if (lastRow == nil || switched) && controls.model.options.mode.needsScreen {
            sampler.observeWallpaper { [weak self] in self?.sampleIfNeeded() }
        }

        // Keep the measured row separate from the one-frame visual prediction.
        projection = nil
        let elapsed = clock - started
        if let display = tracker.link, !switched, !forced, !newApps, elapsed < 0.014,
           environment.magnification, !environment.reduceMotion, !tracker.policy.constrained,
           tracker.motion.deadline <= started {
            let lead = display.targetTimestamp - CACurrentMediaTime() + elapsed / 2
            let estimate = predictor.observe(cursor: cursor, at: started, lead: lead, previous: lastRow, current: row)
            if moved { projection = estimate }
        } else {
            predictor = DockPredictor()
        }

        if moved || newApps {
            let previous = newApps ? updateApps(identities) : nil
            lastRow = row
            let now = clock
            tracker.motion.moved(at: now)
            nextRead = now + tracker.policy.idleInterval
            sampler.invalidateBrightness()
            draw(restyle: newApps || switched, previous: previous)
        } else if wasProjected {
            draw(restyle: false)
        }
        sampleIfNeeded()
    }

    private func switchDisplay(to screen: CGRect) {
        // Keep the current AX result and tracking window, but retire old captures.
        generation += 1
        sampler.reset()
        if tracker.link != nil { tracker.bind(to: screen) }
        guard environment.nativeEnabled, controls.model.options.mode.needsScreen else { return }
        // Native depth detection needs an unobstructed image of the new Dock.
        overlay.hide()
        detectedInset = nil
        appearance = nil
    }

    private func updateApps(_ identities: [Focus]) -> [Int?] {
        let indices = Focus.previousIndices(from: apps, to: identities)
        apps = identities
        if controls.model.options.mode == .manual {
            detectedInset = 8
            appearance = .manual(count: apps.count)
            controls.report("수동 색상 적용 중 · %@", count: apps.count)
        } else {
            appearance = appearance?.remapped(indices)
        }
        return indices
    }

    private func handleUnavailableDock() {
        clearPrediction()
        let now = clock
        if unavailableSince == nil { unavailableSince = now }
        // A disappearing AX item can invalidate one read during reflow.
        if let since = unavailableSince, now - since < 0.18 {
            nextRead = 0
            if tracker.link == nil, let screen = lastRow?.screen {
                tracker.motion.retry(at: now)
                tracker.begin(on: screen)
            }
            return
        }
        tracker.stop()
        _ = controls.checkDock(recheck: true)
        lastPermissionCheck = -.infinity
        hideOverlay()
        controls.report("Dock 아이콘을 찾는 중")
    }

    private func hideOverlay() {
        // Auto-hide can slide back into view during the current pointer window.
        if lastRow != nil {
            generation += 1
            clearRow()
            sampler.invalidateBrightness()
        }
        nextRead = clock + tracker.policy.idleInterval
    }

    private func clearRow() {
        overlay.hide()
        lastRow = nil
        apps = []
        appearance = nil
        detectedInset = nil
        predictor = DockPredictor()
        projection = nil
    }

    private func draw(restyle: Bool, previous: [Int?]? = nil) {
        guard let row = lastRow, let native = detectedInset, let appearance else { return }
        overlay.show(row: row, native: native, options: controls.model.options, appearance: appearance,
                     apps: apps, front: front, restyle: restyle, previous: previous,
                     projection: projection, bridgeJump: tracker.motion.deadline > clock && !environment.reduceMotion)
    }

    private func sampleIfNeeded() {
        guard controls.model.options.mode.needsScreen, authorized,
              !controls.paused, !sleeping, let row = lastRow, unavailableSince == nil else { return }
        guard sampler.begin(at: clock, policy: tracker.policy, tracking: tracker.link != nil,
                            needsAppearance: appearance == nil) else { return }
        let revision = generation, identities = apps, options = controls.model.options
        Task {
            defer {
                sampler.finish()
                // A new display may already be waiting for an old capture to finish.
                if revision != generation { sampleIfNeeded() }
            }
            guard revision == generation, row == lastRow, identities == apps else { return }
            do {
                let sample = try await sampler.capture(row, native: detectedInset, cover: environment.nativeEnabled,
                                                       options: options, previous: appearance)
                guard revision == generation, identities == apps, row == lastRow,
                      options.offset == controls.model.options.offset,
                      options.diameter == controls.model.options.diameter else { return }
                guard sampler.accept(sample) else { return }
                detectedInset = sample.depth
                if controls.model.native != sample.depth { controls.model.native = sample.depth }
                appearance = sample.appearance
                draw(restyle: true)
                controls.report("자동 대비 적용 중 · %@", count: apps.count)
            } catch {
                guard revision == generation else { return }
                sampler.failed(at: clock)
                controls.report("밝기 측정 실패 · 다시 시도 중")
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
