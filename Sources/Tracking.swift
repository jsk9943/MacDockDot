import Foundation

struct TrackingPolicy: Equatable {
    let constrained: Bool

    init(lowPower: Bool, thermal: ProcessInfo.ThermalState, memory: UInt64, cores: Int, slowReads: Bool) {
        constrained = lowPower || thermal == .serious || thermal == .critical ||
            memory <= 8 * 1024 * 1024 * 1024 || cores <= 6 || slowReads
    }

    static func current(slowReads: Bool) -> TrackingPolicy {
        let info = ProcessInfo.processInfo
        return TrackingPolicy(lowPower: info.isLowPowerModeEnabled, thermal: info.thermalState,
                              memory: info.physicalMemory, cores: info.activeProcessorCount, slowReads: slowReads)
    }

    var fps: Int { constrained ? 30 : 60 }
    var sampleInterval: Double { constrained ? 5 : 3 }
    var idleInterval: Double { constrained ? 1.5 : 1 }
    var discoveryInterval: Double { constrained ? 6 : 4 }
}

// One bounded window for a burst of app launches. A delayed launch can arrive
// after the first workspace notification. Recheck membership once after settling.
struct DockMotion {
    private(set) var deadline = 0.0
    private var earliestStop = 0.0
    private var lastChange = 0.0
    private var pointerUntil = 0.0
    private var lastMenuChange = -Double.infinity
    private(set) var rediscoverAt = Double.infinity

    mutating func appEvent(at now: Double) {
        if now >= deadline { deadline = now + 1 }
        earliestStop = now + 0.32
        lastChange = now
        rediscoverAt = now + 0.28
    }

    mutating func retry(at now: Double) { pointerUntil = max(pointerUntil, now + 0.2) }

    mutating func pointerMoved(at now: Double) { pointerUntil = now + 0.36 }

    // Magnification can change even when the cursor is stationary.
    mutating func menuChanged(at now: Double) { lastMenuChange = now }

    func menuTransition(at now: Double) -> Bool { now - lastMenuChange < 0.5 }

    // Keep full cadence through the first 120 ms and while icons move. Once
    // stable, watch for a late change without querying every icon every frame.
    func menuSettled(at now: Double) -> Bool {
        menuTransition(at: now) && now - lastMenuChange >= 0.12 && now - lastChange >= 0.1 &&
            now >= pointerUntil && now >= deadline
    }

    mutating func moved(at now: Double) { lastChange = now }

    mutating func needsDiscovery(at now: Double) -> Bool {
        guard now >= rediscoverAt else { return false }
        rediscoverAt = .infinity
        return true
    }

    func tracking(at now: Double) -> Bool {
        menuTransition(at: now) || now < pointerUntil ||
            (now < deadline && (now < earliestStop || now - lastChange < 0.12))
    }

    func idleInterval(at now: Double, policy: TrackingPolicy) -> Double {
        let elapsed = now - lastChange
        if elapsed >= 60 { return policy.idleInterval * 4 }
        if elapsed >= 15 { return policy.idleInterval * 2 }
        return policy.idleInterval
    }

    mutating func finish() {
        deadline = 0
        pointerUntil = 0
        lastMenuChange = -.infinity
    }
}

struct ReadBudget {
    private var slowCount = 0
    private var reducedUntil = 0.0

    mutating func record(seconds: Double, at now: Double) {
        slowCount = seconds > 0.014 ? slowCount + 1 : 0
        if slowCount >= 3 {
            reducedUntil = now + 3
            slowCount = 0
        }
    }

    func reduced(at now: Double) -> Bool { now < reducedUntil }
}

extension DockRow {
    // Ignore subpixel jitter along the Dock and bounce perpendicular to it.
    func moved(from prior: DockRow) -> Bool {
        guard screen == prior.screen, edge == prior.edge, icons.count == prior.icons.count else { return true }
        return zip(icons, prior.icons).contains { a, b in
            abs(edge == .bottom ? a.midX - b.midX : a.midY - b.midY) >= 0.5
        }
    }
}

extension Appearance {
    // Keep the pre-existing background patches until the next stable capture.
    // An inserted icon must not inherit the following app's patch.
    func remapped(_ indices: [Int?]) -> Appearance {
        func remap<T>(_ old: [T?]) -> [T?] {
            indices.map { index in
                guard let index, old.indices.contains(index) else { return nil }
                return old[index]
            }
        }
        return Appearance(ink: ink, iconInks: remap(iconInks), patches: remap(patches))
    }
}

// Sample the pointer on the same frames as the AX reads. Its speed controls
// confidence, but each icon has its own measured velocity during magnification.
struct DockPredictor {
    private var lastTime = -Double.infinity
    private var lastPosition: CGFloat = 0
    private var lastSpeed: CGFloat = 0

    mutating func observe(cursor: CGPoint, at time: Double, lead: Double,
                          previous: DockRow?, current: DockRow) -> DockProjection? {
        let horizontal = current.edge == .bottom
        let position = horizontal ? cursor.x : cursor.y
        let dt = time - lastTime
        let speed = (0.008...0.040).contains(dt) ? (position - lastPosition) / dt : 0
        defer {
            lastTime = time
            lastPosition = position
            lastSpeed = speed
        }
        guard let previous, previous.screen == current.screen, previous.edge == current.edge,
              previous.icons.count == current.icons.count, current.screen.contains(cursor),
              current.canvas.insetBy(dx: -145, dy: -145).contains(cursor),
              speed * lastSpeed > 0, abs(speed) > 180, abs(speed) < 6000,
              lead > 0 else { return nil }

        // Ramp up only for fast sweeps. Never extrapolate beyond one sample.
        let confidence = min(1, (abs(speed) - 180) / 420)
        return DockProjection(previous: previous, pointer: position,
                              factor: confidence * min(1, min(lead, 1.0 / 60) / dt))
    }
}

struct DockProjection {
    let previous: DockRow
    let pointer: CGFloat
    let factor: Double

    // Compute in global Quartz coordinates. No extra array of predicted frames.
    func offset(for icon: CGRect, at index: Int) -> CGFloat {
        let horizontal = previous.edge == .bottom
        let center = horizontal ? icon.midX : icon.midY
        let size = horizontal ? icon.width : icon.height
        guard abs(center - pointer) <= size * 4 else { return 0 }
        let old = previous.icons[index]
        let delta = center - (horizontal ? old.midX : old.midY)
        guard abs(delta) >= 0.5, abs(delta) < size / 2 else { return 0 }
        let limit = min(5, size / 8)
        return max(-limit, min(limit, delta * factor))
    }
}

struct SampleSchedule {
    private var lastAttempt = -Double.infinity
    private var retryAt = -Double.infinity
    private var retryDelay = 1.0
    private var reference: [Double]?
    private var stableCount = 0
    private var wallpaperChangedAt: Double?

    var firstAttempt: Bool { lastAttempt == -.infinity }

    mutating func wallpaperChanged(at now: Double) {
        // Multiple writes during one transition share the same capture budget.
        wallpaperChangedAt = now
    }

    mutating func invalidateBrightness() {
        reference = nil
        stableCount = 0
    }

    func ready(at now: Double, policy: TrackingPolicy) -> Bool {
        guard now >= retryAt else { return false }
        // Geometry changes must not bypass either the minimum or failure delay.
        let elapsed = now - lastAttempt
        if wallpaperChangedAt != nil || reference == nil { return elapsed >= 0.6 }
        if stableCount >= 6 { return elapsed >= policy.sampleInterval * 4 }
        if stableCount >= 3 { return elapsed >= policy.sampleInterval * 2 }
        return elapsed >= policy.sampleInterval
    }

    mutating func started(at now: Double) { lastAttempt = now }

    mutating func failed(at now: Double) {
        invalidateBrightness()
        retryAt = now + retryDelay
        retryDelay = min(30, retryDelay * 2)
    }

    @discardableResult
    mutating func succeeded(_ brightness: [Double]) -> Bool {
        if let changed = wallpaperChangedAt, lastAttempt < changed { return false }
        retryDelay = 1
        retryAt = -.infinity
        if let changed = wallpaperChangedAt {
            // Take a final sample after the fade, then resume the previous idle
            // cadence without counting transitional colors as instability.
            reference = brightness
            if lastAttempt - changed >= 1.2 { wallpaperChangedAt = nil }
            return true
        }
        // Compare every icon against a fixed reference so gradual changes count.
        if let reference, reference.count == brightness.count,
           zip(reference, brightness).allSatisfy({ abs($0 - $1) < 0.01 }) {
            stableCount = min(stableCount + 1, 6)
        } else {
            reference = brightness
            stableCount = 0
        }
        return true
    }
}
