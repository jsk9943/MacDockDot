// Headless adapters for the comparative benchmark. Never linked into the app.
import AppKit
import QuartzCore

final class ReplayControls {
    final class Model {
        #if HAS_MANUAL_MODE
        var changed: (DotOptions) -> Void = { _ in }
        var options = DotOptions(mode: Replay.manual ? .manual : .automatic) {
            didSet { changed(oldValue) }
        }
        init() { Replay.model = self }
        #else
        var changed: () -> Void = {}
        let options = DotOptions()
        #endif
        func flushOptions() {}
        var native: CGFloat = 8
    }
    let model = Model()
    var changed: () -> Void = {}
    var dockReady: () -> Void = {}
    var paused = false
    var needsRefresh = false
    func showPreferences() {}
    func showSetup() { Replay.setupCount += 1 }
    #if HAS_PERMISSION_MONITOR
    func setPermissionWarning(_ issue: PermissionMonitor.Issue?) { Replay.warning = issue }
    func showUpdatePermissionNotice(for issue: PermissionMonitor.Issue) { Replay.setupCount += 1 }
    #endif
    #if HAS_DOCK_PROBE
    func checkDock(recheck: Bool = false) -> DockAccess.State { Replay.dockState }
    func refresh(dock: DockAccess.State, screen: Bool) {}
    #else
    func refresh(ax: Bool, screen: Bool) {}
    #endif
    func report(_ status: String, count: Int? = nil) {}
}

enum Replay {
    static let workspace = NotificationCenter()
    static let wallpaperStore = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    static let allowed = true
    static var setupCount = 0
    #if HAS_PERMISSION_MONITOR
    static let suite = "local.macdockdots.test." + UUID().uuidString
    static let preferences = UserDefaults(suiteName: suite)!
    static var warning: PermissionMonitor.Issue?
    static var screenGranted = true
    #endif
    #if HAS_DOCK_PROBE
    static var dockState: DockAccess.State = scenario == "denied" ? .denied : .ready
    #endif
    static var screenAccess: Bool {
        #if HAS_MANUAL_MODE
        precondition(model?.options.mode == .automatic, "screen access checked in manual mode")
        #endif
        #if HAS_PERMISSION_MONITOR
        return !manual && screenGranted
        #else
        return !manual
        #endif
    }
    #if HAS_MANUAL_MODE
    static weak var model: ReplayControls.Model?
    static var manualDraws = 0
    static var captures = 0
    #endif
    static let scenario = CommandLine.arguments[1]
    static var manual: Bool { scenario == "manual" || scenario.hasSuffix("-manual") }
    static var spaces: Bool { scenario.hasPrefix("spaces") }
    static var origin = CGPoint(x: 250, y: 850)
    static var hidden = false
    static var busy = false
    static var delayCapture = false
    static var delayRead = false
    static var delayHiddenRead = false
    static var slowHidden = false
    static var failNextVisibleRead = false
    static var pointerHeight: CGFloat?
    static var lightDesktop = false
    static var lastInk: Ink?
    static var dot = CGPoint.zero, cover = CGPoint.zero
    static var shows = 0
    static var displayTest: Bool { scenario.hasPrefix("display") }
    static var secondDisplay = false
    static var secondFrame = false
    static var secondCaptures = 0
    static var linkedX: CGFloat?
    static var bindings = 0
    static var readsAtSwitch = 0
    static let seconds = Double(CommandLine.arguments[2])!
    static var start = 0.0
    static var offsets = 0
    static var mouse: ((NSEvent?) -> Void)?
    static var menuChanged: ((Bool) -> Void)?
    static var menuOpen = false
    static var menuPointer = CGPoint(x: 700, y: 24)

    static func event(_ type: NSEvent.EventType, flags: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: pointer, modifierFlags: flags, timestamp: 0,
                          windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
    }

    static func monitor(matching mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> Void) -> Any {
        mouse = { input in
            let input = input ?? event(.mouseMoved)
            if mask.contains(NSEvent.EventTypeMask(type: input.type)) { handler(input) }
        }
        return mask
    }

    static func removeMonitor(_ monitor: Any) {
        mouse = nil
        menuChanged = nil
    }

    static var sweeping: Bool { scenario == "sweep" || scenario == "sweep-low" }
    static var pointer: CGPoint {
        if let height = pointerHeight {
            if scenario.hasPrefix("spaces-autohide") { return CGPoint(x: 100, y: height) }
            let t = ProcessInfo.processInfo.systemUptime - start
            return CGPoint(x: 100 + 60 * sin(t * 5), y: height)
        }
        if scenario == "menu" { return menuPointer }
        guard sweeping, start.isFinite else { return CGPoint(x: 700, y: 450) }
        let t = ProcessInfo.processInfo.systemUptime - start
        return CGPoint(x: 720 + 400 * sin(2 * .pi * t), y: 24)
    }
    static var reads = 0, samples = 0, draws = 0, hides = 0, ticks = 0
    static let base = (0...20).map { Focus(path: "/Test/Item\($0).app", bundleID: "example.item\($0)") }
    static let image = background(gray: 0.25)
    static let white = background(gray: 1)
    static func background(gray: CGFloat) -> CGImage {
        let context = CGContext(data: nil, width: 2016, height: 44, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(gray: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 2016, height: 44))
        return context.makeImage()!
    }

    static func captureImage(in rect: CGRect) async throws -> CGImage {
        #if HAS_MANUAL_MODE
        captures += 1
        if delayCapture {
            delayCapture = false
            try await Task.sleep(nanoseconds: 120_000_000)
        }
        if displayTest {
            if rect.minX < 0 { secondCaptures += 1 }
            if scenario == "display-stale" && captures == 1 {
                await MainActor.run {
                    secondDisplay = true
                    workspace.post(name: NSWorkspace.didLaunchApplicationNotification, object: nil)
                }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        if scenario == "switch" && captures == 1 {
            // Return an old screenshot only after the app has switched modes.
            await MainActor.run { model?.options.mode = .manual }
            try await Task.sleep(nanoseconds: 150_000_000)
        }
        #endif
        samples += 1
        let source = lightDesktop ? white : image
        return source.cropping(to: CGRect(origin: .zero, size: CGSize(width: rect.width * 2, height: 44)))!
    }

    static func usage() -> (cpu: Double, rss: Double) {
        var r = rusage()
        precondition(getrusage(RUSAGE_SELF, &r) == 0)
        let cpu = Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) +
                  Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6
        return (cpu, Double(r.ru_maxrss) / 1048576)
    }
}

actor ReplayReader {
    func read(pid: pid_t, screens: [CGRect], edge: Edge, running: [String:String], force: Bool,
              discoveryInterval: Double = 1.2, transition: Bool = false, checkVisibility: Bool = false) async -> Observation {
        Replay.reads += 1
        if Replay.spaces {
            if Replay.hidden {
                if Replay.slowHidden {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                } else if Replay.delayHiddenRead {
                    Replay.delayHiddenRead = false
                    try? await Task.sleep(nanoseconds: 160_000_000)
                }
                return .hidden
            }
            if Replay.busy || Replay.failNextVisibleRead {
                Replay.failNextVisibleRead = false
                try? await Task.sleep(nanoseconds: 80_000_000)
                return .unavailable
            }
            let screen = screens[Replay.secondDisplay ? 1 : 0]
            let first = CGRect(x: screen.minX + Replay.origin.x, y: screen.maxY + Replay.origin.y - 900,
                               width: 48, height: 48)
            if Replay.delayRead {
                Replay.delayRead = false
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            let icons = [first, first.offsetBy(dx: 54, dy: 0)]
            return .visible(DockRow(screen: screen, edge: edge, icons: icons), Array(Replay.base.prefix(2)))
        }
        if Replay.scenario == "menu" {
            let icon = CGRect(x: Replay.menuOpen ? 690 : 670, y: 850, width: 48, height: 48)
            return .visible(DockRow(screen: screens[0], edge: edge, icons: [icon]), [Replay.base[0]])
        }
        if Replay.displayTest {
            let screen = screens[Replay.secondDisplay ? 1 : 0]
            let icon = CGRect(x: screen.minX + 150, y: screen.maxY - 50, width: 48, height: 48)
            if Replay.secondDisplay, Replay.readsAtSwitch == 0 { Replay.readsAtSwitch = Replay.reads }
            return .visible(DockRow(screen: screen, edge: edge, icons: [icon]), [Replay.base[0]])
        }
        if Replay.sweeping {
            let pointer = Replay.pointer.x
            var icons = [CGRect]()
            for i in 0..<20 {
                let x = CGFloat(274 + 48 * i)
                let distance = x - pointer
                let weight = exp(-distance * distance / (2 * 84 * 84))
                let center = x + 0.5 * distance * weight
                let size = 48 + 24 * weight
                icons.append(CGRect(x: center - size / 2, y: 898 - size, width: size, height: size))
            }
            return .visible(DockRow(screen: screens[0], edge: edge, icons: icons), Array(Replay.base.prefix(20)))
        }
        let t = max(0, ProcessInfo.processInfo.systemUptime - Replay.start - 0.5)
        let cycle = Int(t)
        let phase = min(1, (t - Double(cycle)) / 0.32)
        let adding = cycle % 2 == 0
        let amount = ["idle", "wallpaper"].contains(Replay.scenario) ? 0 : adding ? phase : 1 - phase
        let n = amount > 0 ? 21 : 20
        var icons = [CGRect]()
        for i in 0..<n {
            icons.append(CGRect(x: 250 + 48 * Double(i) - 24 * amount, y: 850, width: 48, height: 48))
        }
        let row = DockRow(screen: screens[0], edge: edge, icons: icons)
        return .visible(row, Array(Replay.base.prefix(n)))
    }
}

final class ReplayPanel {
    var isVisible = false
    let backingScaleFactor: CGFloat = 2
    var frame = CGRect.zero
    func setFrame(_ value: CGRect, display: Bool) {
        frame = value
        if Replay.displayTest && value.minX < 0 {
            Replay.secondFrame = true
            if Replay.manual { precondition(Replay.reads == Replay.readsAtSwitch) }
        }
        if Replay.scenario == "display-stale" { precondition(value.minX < 0, "old capture published") }
    }
    func orderFrontRegardless() { isVisible = true; Replay.shows += 1 }
    func orderOut(_ sender: Any?) { isVisible = false; Replay.hides += 1 }
}

struct ReplayScreen {
    static let screens = [ReplayScreen(frame: CGRect(x: 0, y: 0, width: 1440, height: 900)),
                          ReplayScreen(frame: CGRect(x: -1920, y: -180, width: 1920, height: 1080))]
    let frame: CGRect
    static var scale: CGFloat = 2
    var backingScaleFactor: CGFloat { Self.scale }
    var deviceDescription: [NSDeviceDescriptionKey: Any] { [:] }
    func displayLink(target: AnyObject, selector: Selector) -> ReplayLink {
        Replay.linkedX = frame.minX
        Replay.bindings += 1
        return ReplayLink(target: target, selector: selector)
    }
}

final class ReplayLink {
    let target: AnyObject
    let selector: Selector
    var timer: Timer?
    var targetTimestamp: Double { CACurrentMediaTime() + (timer?.fireDate.timeIntervalSinceNow ?? 0) }
    var preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    init(target: AnyObject, selector: Selector) { self.target = target; self.selector = selector }
    func add(to loop: RunLoop, forMode mode: RunLoop.Mode) {
        let t = Timer(timeInterval: 1 / Double(preferredFrameRateRange.maximum), target: target,
                      selector: selector, userInfo: nil, repeats: true)
        timer = t
        loop.add(t, forMode: mode)
    }
    func invalidate() { timer?.invalidate() }
}

@main enum ReplayMain {
    #if HAS_PER_ICON_CONTRAST
    @MainActor static func testSpaces() {
        func wait(_ duration: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: duration)) }
        func waitFor(_ timeout: Double, until done: () -> Bool) {
            let end = ProcessInfo.processInfo.systemUptime + timeout
            while !done() && ProcessInfo.processInfo.systemUptime < end { wait(0.005) }
        }
        func change() { Replay.workspace.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil) }
        func checkPosition(x: CGFloat, retreat: CGFloat) {
            precondition(Replay.dot == CGPoint(x: x, y: 9 - retreat), "indicator missed the icon")
            precondition(Replay.cover == CGPoint(x: x, y: 8 - retreat), "native-dot cover drifted")
        }

        Replay.model?.options.offset = 1
        checkPosition(x: 274, retreat: 0)
        if Replay.scenario.hasPrefix("spaces-autohide") {
            // Auto-hide can start before any workspace notification.
            Replay.origin.y += 2
            Replay.pointerHeight = 1
            Replay.mouse?(nil)
            waitFor(0.15) { Replay.dot.y == 7 }
            checkPosition(x: 274, retreat: 2)
            Replay.origin.y += 2
            waitFor(0.15) { Replay.dot.y == 5 }
            checkPosition(x: 274, retreat: 4)
            Replay.hidden = true
            waitFor(0.2) { Replay.hides == 1 }
            precondition(Replay.hides == 1)
            Replay.pointerHeight = nil
            wait(0.65)

            // Move once, then keep the pointer still until a late reveal.
            let before = Replay.captures
            Replay.pointerHeight = 1
            Replay.mouse?(nil)
            wait(0.4)
            Replay.hidden = false
            let hiddenReads = Replay.reads
            waitFor(0.18) { Replay.reads > hiddenReads }
            precondition(Replay.reads > hiddenReads, "late auto-show missed stationary pointer")
            wait(0.06)
            if Replay.manual { checkPosition(x: 274, retreat: 4) }
            precondition(Replay.captures == before, "measured native dots before the Dock returned")
            Replay.origin.y -= 4
            waitFor(0.38) { Replay.shows == 2 && Replay.dot.y == 9 }
            checkPosition(x: 274, retreat: 0)
            precondition(Replay.shows == 2 && Replay.captures == before + (Replay.manual ? 0 : 1))

            // Leave from inside an icon, after tracking has already stopped.
            Replay.pointerHeight = 30
            Replay.mouse?(nil)
            wait(0.8)
            Replay.pointerHeight = 80
            Replay.mouse?(nil)
            wait(0.41)
            Replay.hidden = true
            waitFor(0.18) { Replay.hides == 2 }
            precondition(Replay.hides == 2, "stale indicator after delayed auto-hide")
            print("Passed \(Replay.scenario), retreat before notification, delayed auto-show and auto-hide")
            return
        }
        if Replay.scenario.hasPrefix("spaces-overlap") {
            // Other events can keep the link alive beyond the Space deadline.
            // A partially returned row must not overwrite the resting inset.
            Replay.hidden = true
            change()
            wait(1.4)
            change()
            wait(1.08)
            Replay.menuChanged?(true)
            wait(0.16)
            let before = Replay.captures
            Replay.origin.y += 4
            Replay.hidden = false
            wait(0.13)
            if Replay.manual { checkPosition(x: 274, retreat: 4) }
            precondition(Replay.captures == before, "measured a partial Dock on the original screen")
            Replay.origin.y -= 4
            waitFor(0.38) { Replay.shows == 2 && Replay.dot.y == 9 }
            precondition(Replay.shows == 2)
            checkPosition(x: 274, retreat: 0)

            // The next reveal arrives on the second monitor after auto-hide.
            Replay.hidden = true
            change()
            wait(2.15)
            Replay.start = ProcessInfo.processInfo.systemUptime
            Replay.pointerHeight = 1
            Replay.mouse?(nil)
            wait(0.07)
            let links = Replay.bindings
            let count = Replay.captures
            Replay.secondDisplay = true
            Replay.hidden = false
            for step in 1...10 {
                Replay.origin.y = 850 + 0.6 * CGFloat(11 - step)
                Replay.origin.x += 2
                wait(0.035)
            }
            precondition(Replay.captures == count, "measured an unsettled inset on the new screen")
            Replay.origin.y = 850
            waitFor(0.4) { Replay.shows == 3 }
            precondition(Replay.shows == 3 && Replay.linkedX == ReplayScreen.screens[1].frame.minX)
            precondition(Replay.bindings == links + 1, "did not rebind exactly once to the second screen")
            checkPosition(x: 294, retreat: 0)
            if Replay.manual { precondition(Replay.captures == 0) }
            print("Passed \(Replay.scenario), menu overlap, partial return and display link")
            return
        }
        if Replay.scenario.hasPrefix("spaces-recovery") {
            // Keep the display link running without moving the icons. A
            // wallpaper change still needs one sample after the fade.
            Replay.start = ProcessInfo.processInfo.systemUptime
            Replay.pointerHeight = 60
            change()
            wait(0.78)
            Replay.lightDesktop = true
            waitFor(0.45) { Replay.lastInk == .black }
            precondition(Replay.lastInk == .black, "moving cursor blocked the new Space's colors")
            wait(0.15)
            let start = Replay.reads
            wait(0.6)
            let distant = Replay.reads - start
            let entering = Replay.reads
            Replay.pointerHeight = 1
            wait(0.6)
            let near = Replay.reads - entering
            precondition((1...10).contains(distant) && near > distant + 3, "unexpected pointer cadence")
            Replay.pointerHeight = nil

            // An intermediate inset must not become the new resting position
            // when the display link stops before the row has fully returned.
            change()
            Replay.origin.y += 4
            wait(1.12)
            checkPosition(x: 274, retreat: 4)
            Replay.origin.y -= 4
            waitFor(0.65) { Replay.dot.y == 9 }
            checkPosition(x: 274, retreat: 0)

            Replay.slowHidden = true
            Replay.hidden = true
            for _ in 0..<7 { change(); wait(0.06) }
            precondition(Replay.hides == 1, "slow hidden responses left marks over full screen")
            Replay.slowHidden = false
            wait(1.45)
            change()
            wait(1.25)
            Replay.failNextVisibleRead = true
            Replay.hidden = false
            let visible = ProcessInfo.processInfo.systemUptime
            waitFor(0.75) { Replay.shows == 2 }
            let delay = Int((ProcessInfo.processInfo.systemUptime - visible) * 1000)
            precondition(!Replay.failNextVisibleRead && Replay.shows == 2, "late reveal missed a retry")
            for _ in 0..<8 { Replay.origin.x += 3; wait(0.021) }
            waitFor(0.12) { Replay.dot.x == 298 }
            checkPosition(x: 298, retreat: 0)

            change()
            let slide = ProcessInfo.processInfo.systemUptime
            while ProcessInfo.processInfo.systemUptime - slide < 3.24 {
                Replay.origin.x += 1
                wait(0.021)
            }
            waitFor(0.20) { Replay.dot.x == Replay.origin.x + 24 }
            checkPosition(x: Replay.origin.x + 24, retreat: 0)
            wait(0.23)
            let stopped = Replay.reads
            wait(0.25)
            precondition(Replay.reads == stopped, "continued polling a stopped slide")
            print("Passed \(Replay.scenario), late reveal with retry +\(delay) ms, distant/edge reads \(distant)/\(near)")
            return
        }
        let initial = Replay.captures
        for _ in 0..<3 {
            let before = Replay.reads
            change()
            wait(0.06)
            precondition(Replay.reads > before, "Space change waited for the idle timer")
        }
        Replay.workspace.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        precondition(Replay.hides == 0 && Replay.shows == 1 && Replay.captures == initial,
                     "unchanged Dock blinked or was recaptured during a burst")
        Replay.origin = CGPoint(x: 274, y: 854)
        wait(0.08)
        checkPosition(x: 298, retreat: 4)
        Replay.origin.y = 850
        wait(0.08)
        checkPosition(x: 298, retreat: 0)
        wait(0.43)
        Replay.lightDesktop = true
        wait(0.44)
        precondition(Replay.captures == initial + (Replay.manual ? 0 : 1), "expected one settled refresh")
        precondition(Replay.manual || Replay.lastInk == .black, "sampled before the wallpaper fade finished")

        // Hide and return before another screenshot is due. A held appearance
        // must only be shown after the Dock comes back at its new position.
        Replay.hidden = true
        change()
        wait(0.12)
        precondition(Replay.hides == 1 && Replay.shows == 1, "left marks over a full-screen app")
        Replay.hidden = false
        Replay.origin.x = 310
        wait(0.09)
        checkPosition(x: 334, retreat: 0)
        precondition(Replay.shows == 2, "waited for the capture interval before showing the Dock")

        // An old AX response must not move the layers on a later desktop.
        let draws = Replay.draws
        Replay.delayRead = true
        Replay.origin.x = 500
        change()
        waitFor(0.12) { !Replay.delayRead }
        precondition(!Replay.delayRead)
        Replay.origin.x = 310
        change()
        wait(0.14)
        precondition(Replay.draws == draws, "published an obsolete position")
        checkPosition(x: 334, retreat: 0)

        Replay.busy = true
        for _ in 0..<7 { change(); wait(0.06) }
        precondition(Replay.hides == 2, "stale marks remained while the Dock was unavailable")
        Replay.busy = false
        waitFor(0.22) { Replay.shows == 3 }
        precondition(Replay.shows == 3, "long AX interruption stopped Space tracking")

        Replay.hidden = true
        change()
        wait(1.34)
        let idle = Replay.reads
        wait(0.14)
        precondition(Replay.reads - idle <= 1 && Replay.hides == 3, "full screen left tracking active")
        let start = ProcessInfo.processInfo.systemUptime
        change()
        wait(0.12)
        Replay.hidden = false
        waitFor(0.23) { Replay.shows == 4 }
        let restored = ProcessInfo.processInfo.systemUptime - start
        precondition(Replay.shows == 4, "missed delayed Dock reveal with a stationary pointer")
        checkPosition(x: 334, retreat: 0)
        if Replay.manual {
            precondition(Replay.captures == 0, "screenshots in Manual Colors")
        } else {
            wait(0.95)
            Replay.delayCapture = true
            change()
            waitFor(1) { !Replay.delayCapture }
            precondition(!Replay.delayCapture)
            let count = Replay.draws
            change()
            wait(0.2)
            precondition(Replay.draws == count, "published a capture from an earlier Space")
            waitFor(0.88) { Replay.draws > count }
            precondition(Replay.draws > count, "missed new background with identical geometry")

            Replay.hidden = true
            change()
            wait(1.34)
            Replay.hidden = false
            Replay.delayCapture = true
            change()
            waitFor(0.12) { !Replay.delayCapture }
            precondition(!Replay.delayCapture)
            Replay.origin.x += 16
            waitFor(0.33) { Replay.shows == 5 }
            precondition(Replay.shows == 5, "lost the initial frame to a moving Dock")
            checkPosition(x: 350, retreat: 0)
        }

        // Reveal just after the last throttled read. Check again at teardown
        // even if no cached row exists and the pointer has never moved.
        let before = Replay.shows
        change()
        wait(0.78)
        Replay.hidden = true
        waitFor(0.2) { Replay.hides == before }
        precondition(Replay.hides == before, "missed full-screen entry before the last poll")
        wait(1.35)
        change()
        wait(1.07)
        Replay.delayHiddenRead = true
        waitFor(0.12) { !Replay.delayHiddenRead }
        precondition(!Replay.delayHiddenRead, "did not issue the delayed hidden read")
        Replay.hidden = false
        waitFor(0.33) { Replay.shows > before }
        precondition(Replay.shows == before + 1, "missed the last frame of full-screen exit")
        ReplayScreen.scale = 1
        Replay.workspace.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        wait(0.15)
        precondition(Replay.hides == before + 1 && Replay.shows == before + 2, "real screen change didn't refresh the panel")
        if Replay.manual { precondition(Replay.captures == 0, "manual mode captured the desktop") }
        print("Passed \(Replay.scenario), delayed reveal at 120 ms, restored by \(Int(restored * 1000)) ms")
    }
    #endif

    @MainActor static func main() {
        _ = NSApplication.shared
        #if HAS_PERMISSION_MONITOR
        defer { Replay.preferences.removePersistentDomain(forName: Replay.suite) }
        if Replay.scenario == "upgrade" {
            Replay.preferences.set(true, forKey: "SUHasLaunchedBefore")
            Replay.dockState = .missing
        }
        #endif
        try! FileManager.default.createDirectory(at: Replay.wallpaperStore, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: Replay.wallpaperStore) }
        let app = AppDelegate()
        Replay.start = .infinity
        app.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.2))
        #if HAS_PER_ICON_CONTRAST
        if Replay.spaces {
            testSpaces()
            withExtendedLifetime(app) {}
            return
        }
        #endif
        #if HAS_MANUAL_MODE
        if Replay.scenario == "wallpaper" {
            func wait(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
            func change() {
                let file = Replay.wallpaperStore.appendingPathComponent("Index.plist")
                for i in 0..<6 { try! Data([UInt8(i)]).write(to: file, options: .atomic) }
            }
            let initial = Replay.captures
            let draws = Replay.draws
            change()
            wait(0.4)
            precondition(Replay.captures == initial + 1 && Replay.draws > draws, "missed or duplicated refresh")
            wait(2.4)
            let settled = Replay.captures
            precondition((2...3).contains(settled - initial), "unbounded or missing fade samples")
            change()
            wait(0.4)
            precondition(Replay.captures == settled + 1, "lost watcher after atomic replacement")
            Replay.model?.options.mode = .manual
            change()
            wait(1.5)
            precondition(Replay.captures == settled + 1, "wallpaper refresh leaked into manual mode")
            print("Passed wallpaper burst, fade, repeat change and manual mode (\(settled - initial) captures during transition)")
            return
        }
        #endif
        if Replay.scenario == "menu" {
            let initialReads = Replay.reads
            func wait(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
            func transition(_ trigger: () -> Void) {
                let reads = Replay.reads
                trigger()
                wait(0.08)
                precondition(Replay.reads > reads, "menu event waited for idle polling")
                // Dock starts moving after the initial read, without a mouse move.
                let draws = Replay.draws
                Replay.menuOpen.toggle()
                wait(0.1)
                precondition(Replay.draws > draws, "missed Dock movement after menu event")
                wait(0.4)
                let settled = Replay.reads
                wait(0.1)
                precondition(Replay.reads == settled, "still tracking a stationary menu")
            }
            transition {
                Replay.mouse?(Replay.event(.rightMouseDown))
                Replay.mouse?(Replay.event(.rightMouseUp))
            }
            Replay.menuPointer.y = 400
            transition { Replay.mouse?(Replay.event(.leftMouseDown)) }
            Replay.menuPointer.y = 24
            transition {
                Replay.mouse?(Replay.event(.leftMouseDown, flags: .control))
                Replay.mouse?(Replay.event(.leftMouseUp))
            }
            Replay.menuPointer.y = 400
            transition { Replay.menuChanged?(false) }
            transition { Replay.menuChanged?(true) }
            transition { Replay.menuChanged?(false) }
            let reads = Replay.reads
            Replay.mouse?(Replay.event(.rightMouseDown))
            Replay.mouse?(Replay.event(.leftMouseDown))
            wait(0.08)
            precondition(Replay.reads == reads, "unrelated clicks restarted tracking")
            print("Passed stationary Dock menu, Control-click, outside click and AX open/close checks (\(reads - initialReads) reads across 6 transitions)")
            return
        }
        #if HAS_DOCK_PROBE
        #if HAS_PER_ICON_CONTRAST
        if Replay.displayTest {
            if Replay.scenario != "display-stale" {
                precondition(Replay.draws > 0)
                Replay.secondDisplay = true
                Replay.workspace.post(name: NSWorkspace.didLaunchApplicationNotification, object: nil)
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
            }
            precondition(Replay.secondFrame, "did not use new screen before the next idle poll")
            precondition(Replay.secondCaptures == (Replay.manual ? 0 : 1))
            if Replay.manual { precondition(Replay.captures == 0 && Replay.hides == 0) }
            let count = Replay.captures
            Replay.model?.options.perIconContrast.toggle()
            precondition(Replay.captures == count, "scope switch captured again")
            print("Passed \(Replay.scenario) checks")
            return
        }
        #endif
        #if HAS_PERMISSION_MONITOR
        if Replay.scenario == "upgrade" {
            precondition(Replay.setupCount == 0 && Replay.warning == .dock && Replay.reads == 0)
            Replay.dockState = .ready
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
            precondition(Replay.warning == nil && Replay.draws > 0)
            Replay.workspace.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
            Replay.screenGranted = false
            Replay.workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
            precondition(Replay.warning == nil)
            let captures = Replay.captures
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.2))
            precondition(Replay.warning == .screen && Replay.captures == captures)
            Replay.model?.options.mode = .manual
            precondition(Replay.warning == nil)
            Replay.model?.options.mode = .automatic
            Replay.screenGranted = true
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
            precondition(Replay.setupCount == 0 && Replay.warning == nil && Replay.captures > captures)
            print("Passed quiet upgrade, wake, mode switch and permission recovery checks")
            return
        }
        #endif
        if Replay.scenario == "denied" {
            precondition(Replay.setupCount == 1 && Replay.reads == 0 && Replay.captures == 0)
            Replay.dockState = .ready
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
            precondition(Replay.setupCount == 1 && Replay.reads > 0 && Replay.captures > 0 && Replay.draws > 0)
            print("Passed Dock denial and recovery checks")
            return
        }
        #endif
        let epoch = Date()
        Replay.start = ProcessInfo.processInfo.systemUptime
        Replay.reads = 0; Replay.samples = 0; Replay.draws = 0; Replay.hides = 0; Replay.ticks = 0
        if Replay.sweeping {
            let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in Replay.mouse?(nil) }
            RunLoop.main.add(timer, forMode: .common)
        } else if Replay.scenario != "idle" {
            for i in 0..<Int(Replay.seconds) {
                let launch = i % 2 == 0
                func schedule(_ event: Notification.Name, _ offset: Double) {
                    // Use absolute fire dates. Dispatch asyncAfter may coalesce
                    // distant deadlines beyond the entire simulated animation.
                    let date = epoch.addingTimeInterval(Double(i) + offset)
                    let timer = Timer(fire: date, interval: 0, repeats: false) { _ in
                        Replay.workspace.post(name: event, object: nil)
                    }
                    RunLoop.main.add(timer, forMode: .common)
                }
                if launch { schedule(NSWorkspace.willLaunchApplicationNotification, 0.48) }
                schedule(launch ? NSWorkspace.didLaunchApplicationNotification : NSWorkspace.didTerminateApplicationNotification,
                         launch ? 0.60 : 0.50)
            }
        }
        let before = Replay.usage()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: Replay.seconds))
        #if HAS_MANUAL_MODE
        if Replay.scenario == "manual" || Replay.scenario == "switch" {
            precondition(Replay.manualDraws > 0, "no manual indicators drawn")
            precondition(Replay.captures == (Replay.scenario == "manual" ? 0 : 1), "unexpected screenshot")
            Replay.model?.options.mode = .automatic
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.7))
            if Replay.scenario == "manual" {
                precondition(Replay.captures == 0, "capture despite denied access")
            } else {
                precondition(Replay.captures > 1, "automatic capture did not resume")
            }
            print("Passed \(Replay.scenario) mode checks")
            return
        }
        #endif
        let elapsed = ProcessInfo.processInfo.systemUptime - Replay.start
        let after = Replay.usage()
        let pct = (after.cpu - before.cpu) / elapsed * 100
        let row = String(format: "%@,%.3f,%.4f,%.2f,%d,%d,%d,%d,%d", Replay.scenario, elapsed, pct, after.rss,
                         Replay.ticks, Replay.reads, Replay.samples, Replay.draws, Replay.hides)
        print(CommandLine.arguments.contains("--prediction") ? row + ",\(Replay.offsets)" : row)
        withExtendedLifetime(app) {}
    }
}
