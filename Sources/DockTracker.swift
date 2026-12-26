import AppKit
import QuartzCore

@MainActor
final class DockTracker: NSObject {
    var onRead: () -> Void = {}
    var onStop: () -> Void = {}
    var motion = DockMotion()
    var lastFrame = -Double.infinity
    private(set) var pointer = CGPoint.zero
    private(set) var link: CADisplayLink?
    private(set) var policy = TrackingPolicy.current(slowReads: false)
    private var budget = ReadBudget()
    private var mouseMonitor: Any?
    private var lastPointerCheck = -Double.infinity
    private var screens = [CGRect]()
    private var edge = Edge.bottom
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
        stop()
        motion = DockMotion()
        pointer = .zero
        lastPointerCheck = -.infinity
    }

    func poll(_ environment: DockEnvironment, at now: Double) {
        screens = environment.screens
        edge = environment.edge
        updatePolicy(at: now)
        if mouseMonitor == nil {
            mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
                if self?.link == nil { self?.checkPointer() }
            }
        }
        if link == nil { checkPointer() }
        if link != nil && !motion.tracking(at: now) { stop(); onStop() }
    }

    private func checkPointer() {
        let now = clock
        guard let primary = screens.first, link != nil || now - lastPointerCheck >= 1.0 / 60 else { return }
        lastPointerCheck = now
        let location = NSEvent.mouseLocation
        let cursor = CGPoint(x: location.x, y: primary.height - location.y)
        guard cursor != pointer else { return }
        pointer = cursor
        guard let screen = screens.first(where: {
            edge.strip(on: $0, icons: [$0]).insetBy(dx: -145, dy: -145).contains(cursor)
        }) else { return }
        motion.pointerMoved(at: now)
        if link == nil { begin(on: screen) }
    }

    func begin(on rect: CGRect?) {
        if link == nil, let rect { bind(to: rect) }
        if clock - lastFrame >= 0.8 / Double(policy.fps) { onRead() }
    }

    func bind(to rect: CGRect) {
        guard let index = screens.firstIndex(of: rect),
              let screen = NSScreen.screens.dropFirst(index).first else { return }
        link?.invalidate()
        let display = screen.displayLink(target: self, selector: #selector(frame))
        display.preferredFrameRateRange = frameRateRange
        display.add(to: .main, forMode: .common)
        link = display
    }

    func stop() {
        link?.invalidate()
        link = nil
        motion.finish()
        lastFrame = -.infinity
    }

    @objc private func frame() {
        let now = clock
        guard motion.tracking(at: now) else {
            stop()
            onStop()
            return
        }
        guard now - lastFrame >= 0.8 / Double(policy.fps) else { return }
        checkPointer()
        onRead()
    }
}
