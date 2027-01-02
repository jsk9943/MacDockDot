import AppKit
import ApplicationServices
import QuartzCore

@MainActor
final class DockTracker: NSObject {
    var onRead: () -> Void = {}
    var onStop: (_ trackedSpaceChange: Bool) -> Void = { _ in }
    var motion = DockMotion()
    var lastFrame = -Double.infinity
    private(set) var pointer = CGPoint.zero
    private(set) var link: CADisplayLink?
    private var linkedScreen: CGRect?
    private(set) var policy = TrackingPolicy.current(slowReads: false)
    private var budget = ReadBudget()
    private var mouseMonitor: Any?
    private var menuObserver: AXObserver?
    private var menuScreen: CGRect?
    private var lastPointerCheck = -Double.infinity
    private var screens = [CGRect]()
    private var edge = Edge.bottom
    private var magnification = false
    private var nearEdge = false
    private var pointerScreen: CGRect?
    private var clock: Double { ProcessInfo.processInfo.systemUptime }

    private var frameRateRange: CAFrameRateRange {
        CAFrameRateRange(minimum: 30, maximum: Float(policy.fps), preferred: Float(policy.fps))
    }

    func recordRead(seconds: Double, at now: Double) {
        budget.record(seconds: seconds, at: now)
        if budget.reduced(at: now) && !policy.constrained { updatePolicy(at: now) }
    }

    private func updatePolicy(at now: Double) {
        let updated = TrackingPolicy.current(slowReads: budget.reduced(at: now))
        if updated != policy {
            policy = updated
            link?.preferredFrameRateRange = frameRateRange
        }
    }

    func reset() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
        if let menuObserver {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(menuObserver), .commonModes)
        }
        menuObserver = nil
        menuScreen = nil
        stop()
        motion = DockMotion()
        pointer = .zero
        nearEdge = false
        pointerScreen = nil
        lastPointerCheck = -.infinity
    }

    func poll(_ environment: DockEnvironment, at now: Double) {
        screens = environment.screens
        edge = environment.edge
        magnification = environment.magnification
        updatePolicy(at: now)
        if mouseMonitor == nil {
            observeMenus(pid: environment.pid)
            let events: NSEvent.EventTypeMask = [.mouseMoved, .rightMouseDown, .rightMouseUp, .leftMouseDown, .leftMouseUp]
            mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
                if event.type == .mouseMoved {
                    if self?.link == nil { self?.checkPointer() }
                } else {
                    self?.checkClick(event)
                }
            }
        }
        if link == nil { checkPointer() }
        if link != nil && !motion.tracking(at: now) { finishTracking() }
    }

    private func observeMenus(pid: pid_t) {
        var observer: AXObserver?
        guard AXObserverCreate(pid, { _, _, name, context in
            guard let context else { return }
            MainActor.assumeIsolated {
                let tracker = Unmanaged<DockTracker>.fromOpaque(context).takeUnretainedValue()
                tracker.menuChanged(opened: name as String == kAXMenuOpenedNotification)
            }
        }, &observer) == .success, let observer else { return }
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock, 0.08)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for name in [kAXMenuOpenedNotification, kAXMenuClosedNotification] {
            AXObserverAddNotification(observer, dock, name as CFString, context)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        menuObserver = observer
    }

    // Start on the press even if Dock posts its notification late or not at all.
    // The next click can dismiss the menu well outside the Dock's tracking strip.
    private func checkClick(_ event: NSEvent) {
        let contextClick = event.type == .rightMouseDown ||
            (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        if contextClick, let screen = nearbyScreen(at: cursorLocation) {
            menuScreen = screen
            menuChanged(opened: true)
        } else if menuScreen != nil {
            menuChanged(opened: event.type == .rightMouseUp || event.type == .leftMouseUp)
        }
    }

    private func menuChanged(opened: Bool) {
        pointer = cursorLocation
        let screen = menuScreen ?? nearbyScreen(at: pointer) ?? screens.first
        menuScreen = opened ? screen : nil
        motion.menuChanged(at: clock)
        begin(on: screen)
    }

    private var cursorLocation: CGPoint {
        let location = NSEvent.mouseLocation
        return CGPoint(x: location.x, y: (screens.first?.height ?? 0) - location.y)
    }

    private func nearbyScreen(at cursor: CGPoint) -> CGRect? {
        screens.first {
            edge.strip(on: $0, icons: [$0]).insetBy(dx: -145, dy: -145).contains(cursor)
        }
    }

    private func checkPointer() {
        let now = clock
        guard link != nil || now - lastPointerCheck >= 1.0 / 60 else { return }
        lastPointerCheck = now
        let cursor = cursorLocation
        guard cursor != pointer else { return }
        let previousScreen = pointerScreen, previous = pointer
        pointer = cursor
        let screen = nearbyScreen(at: cursor)
        pointerScreen = screen
        func distance(_ point: CGPoint, _ display: CGRect) -> CGFloat {
            abs(edge.gap(from: CGRect(origin: point, size: .zero), on: display))
        }
        // Fast tracking is still needed at the edge for auto-hide, even
        // without magnification. Further away a stationary row can coast.
        let gap = screen.map { distance(cursor, $0) } ?? .infinity
        nearEdge = gap <= Edge.stripDepth
        // A pointer can leave from the middle of an icon without crossing
        // the narrow strip that triggers auto-show.
        if let previousScreen, !nearEdge, gap > distance(previous, previousScreen) {
            motion.leftEdge(at: now)
            if screen == nil, link == nil, motion.tracking(at: now) { begin(on: previousScreen) }
        }
        guard let screen else { return }
        motion.pointerMoved(at: now, nearEdge: nearEdge)
        if link == nil { begin(on: screen) }
    }

    func begin(on rect: CGRect?) {
        if link == nil, let rect { bind(to: rect) }
        if clock - lastFrame >= 0.8 / Double(policy.fps) { onRead() }
    }

    func bind(to rect: CGRect) {
        guard linkedScreen != rect else { return }
        guard let index = screens.firstIndex(of: rect),
              let screen = NSScreen.screens.dropFirst(index).first else { return }
        link?.invalidate()
        let display = screen.displayLink(target: self, selector: #selector(frame))
        display.preferredFrameRateRange = frameRateRange
        display.add(to: .main, forMode: .common)
        link = display
        linkedScreen = rect
    }

    func stop() {
        link?.invalidate()
        link = nil
        linkedScreen = nil
        motion.finish()
        lastFrame = -.infinity
    }

    private func finishTracking() {
        let trackedSpaceChange = motion.trackedSpaceChange
        stop()
        onStop(trackedSpaceChange)
    }

    @objc private func frame() {
        let now = clock
        guard motion.tracking(at: now) else { finishTracking(); return }
        guard now - lastFrame >= 0.8 / Double(policy.fps) else { return }
        checkPointer()
        if now - lastFrame < motion.transitionInterval(at: now) { return }
        if !magnification, !nearEdge, now - lastFrame < 0.08, motion.canThrottlePointer(at: now) { return }
        onRead()
    }
}
