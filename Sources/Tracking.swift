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
    static let revealLimit = 0.95
    private(set) var deadline = 0.0
    private var earliestStop = 0.0
    private var lastChange = 0.0
    private var pointerUntil = 0.0
    private var edgeCheck: (until: Double, hiding: Bool)?
    private var lastMenuChange = -Double.infinity
    private var lastSpaceChange = -Double.infinity
    private var spaceUntil = -Double.infinity
    private var slideCheckUntil = -Double.infinity
    private var revealStarted = -Double.infinity
    private var revealUntil = -Double.infinity
    private var hiddenSince: Double?
    private(set) var rediscoverAt = Double.infinity

    mutating func appEvent(at now: Double) {
        if now >= deadline { deadline = now + 1 }
        earliestStop = now + 0.32
        lastChange = now
        rediscoverAt = now + 0.28
    }

    mutating func retry(at now: Double) {
        lastChange = now
        pointerUntil = max(pointerUntil, now + 0.2)
    }

    mutating func pointerMoved(at now: Double, nearEdge: Bool = false) {
        pointerUntil = now + 0.36
        if nearEdge { edgeCheck = (now + 0.9, false) }
    }

    mutating func leftEdge(at now: Double) {
        edgeCheck = hiddenSince == nil ? (now + 0.6, true) : nil
    }

    // Auto-show and auto-hide can lag behind a stationary pointer. Check
    // briefly for the expected visibility change, then resume idle polling.
    private func checkingEdge(at now: Double) -> Bool {
        guard let edgeCheck, now >= pointerUntil, now < edgeCheck.until else { return false }
        return edgeCheck.hiding == (hiddenSince == nil)
    }

    // Magnification can change even when the cursor is stationary.
    mutating func menuChanged(at now: Double) { lastMenuChange = now }

    func menuTransition(at now: Double) -> Bool { now - lastMenuChange < 0.5 }

    // A Space can change before the Dock has returned from full screen. Extend
    // the same tracking window on a rapid swipe, independently of app launches.
    mutating func spaceChanged(at now: Double) {
        if !spaceTransition(at: now) { lastChange = now }
        slideCheckUntil = -.infinity
        lastSpaceChange = now
        spaceUntil = now + 0.9
    }

    // A hidden or unresponsive Dock can return just after the normal deadline.
    // Never extend the tail relative to a poll, only to the last Space change.
    mutating func dockMissing(at now: Double) {
        if spaceTransition(at: now) { spaceUntil = max(spaceUntil, lastSpaceChange + 1.2) }
    }

    func spaceTransition(at now: Double) -> Bool { now < spaceUntil }
    var trackedSpaceChange: Bool { spaceUntil.isFinite }

    // A final read can be the first frame of a new slide. Keep the timestamp
    // after the display link stops, without keeping that link alive.
    func watchingForReturn(at now: Double) -> Bool { now - lastSpaceChange < 2 }

    // Auto-hide can bring the Dock back long after the Space change. A row
    // already at the edge needs just a short check for horizontal movement.
    mutating func followReveal(at now: Double, partial: Bool) {
        revealStarted = now
        revealUntil = now + (partial ? 0.30 : 0.14)
    }

    func followingReveal(at now: Double) -> Bool { now < revealUntil }

    func movingAfterReveal(at now: Double) -> Bool {
        followingReveal(at: now) && lastChange > revealStarted && !stableForRetry(at: now)
    }

    // Only a continuously moving row can reach the display-link cap.
    // Check at 10 Hz after that, stopping on a stationary read or after 2 s.
    func needsSlideCheck(at now: Double) -> Bool {
        now < slideCheckUntil && now - lastChange < 0.1
    }

    mutating func hiddenInterval(at now: Double, policy: TrackingPolicy) -> Double {
        if hiddenSince == nil { hiddenSince = now }
        // Leave one ordinary tick due after an edge probe, too.
        if watchingForReturn(at: now) || checkingEdge(at: now) { return 0 }
        return idleInterval(at: now, policy: policy)
    }

    func transition(at now: Double) -> Bool { spaceTransition(at: now) || menuTransition(at: now) }

    // A fresh notification triggers a read in begin(). Subsequent notifications
    // needn't restart full-rate polling if none of the icons have moved.
    func transitionInterval(at now: Double) -> Double {
        if checkingEdge(at: now), !transition(at: now), now >= deadline { return 0.08 }
        guard transition(at: now), now - lastMenuChange >= 0.12,
              now >= pointerUntil, now >= deadline else { return 0 }
        let spaceAge = now - lastSpaceChange
        // A long uninterrupted slide gets a few inexpensive confirmation
        // reads after the full-rate budget ends. Pointer and menu events win.
        if !menuTransition(at: now), spaceAge >= 1.8 { return 0.08 }
        guard now - lastChange >= 0.1 else { return 0 }
        return !menuTransition(at: now) && spaceAge >= 0.4 ? 0.08 : 0.045
    }

    func transitionSettled(at now: Double) -> Bool {
        guard now - lastChange >= 0.1 else { return false }
        // A pointer moving past a stationary Dock can keep the link alive
        // indefinitely. Don't let that block the new desktop's first colors.
        if trackedSpaceChange { return now - lastSpaceChange >= 0.85 && !menuTransition(at: now) }
        return transitionInterval(at: now) > 0
    }

    func canThrottlePointer(at now: Double) -> Bool {
        now < pointerUntil && !transition(at: now) && !followingReveal(at: now) &&
            now >= deadline && now - lastChange >= 0.1
    }

    func stableForRetry(at now: Double) -> Bool { now - lastChange >= 0.04 }

    mutating func moved(at now: Double) {
        hiddenSince = nil
        lastChange = now
        if followingReveal(at: now) && now > revealStarted {
            revealUntil = max(revealUntil, min(now + 0.18, revealStarted + Self.revealLimit))
        }
        if spaceTransition(at: now) || watchingForReturn(at: now) {
            // Follow a row that is still sliding at the deadline, with a hard
            // cap even if the reported coordinates never settle.
            spaceUntil = max(spaceUntil, min(now + 0.15, lastSpaceChange + 3))
        }
    }

    mutating func needsDiscovery(at now: Double) -> Bool {
        guard now >= rediscoverAt else { return false }
        rediscoverAt = .infinity
        return true
    }

    func tracking(at now: Double) -> Bool {
        transition(at: now) || followingReveal(at: now) || now < pointerUntil || checkingEdge(at: now) ||
            (now < deadline && (now < earliestStop || now - lastChange < 0.12))
    }

    func idleInterval(at now: Double, policy: TrackingPolicy) -> Double {
        let elapsed = now - max(lastChange, hiddenSince ?? lastChange)
        if elapsed >= 60 { return policy.idleInterval * 4 }
        if elapsed >= 15 { return policy.idleInterval * 2 }
        return policy.idleInterval
    }

    mutating func finish() {
        if trackedSpaceChange && spaceUntil >= lastSpaceChange + 3 {
            slideCheckUntil = spaceUntil + 2
        }
        deadline = 0
        pointerUntil = 0
        edgeCheck = nil
        revealUntil = -.infinity
        lastMenuChange = -.infinity
        spaceUntil = -.infinity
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

    // Use the first colors while the same icon is still over the sampled
    // area. Allow a little more travel for a rigid slide than a reflow.
    func canReuseRevealSample(from prior: DockRow) -> Bool {
        guard screen == prior.screen, edge == prior.edge, icons.count == prior.icons.count,
              let first = icons.first, let old = prior.icons.first else { return false }
        let horizontal = edge == .bottom
        let shift = horizontal ? first.midX - old.midX : first.midY - old.midY
        let sliding = abs(shift) >= Appearance.patchSize / 2
        return zip(icons, prior.icons).allSatisfy { a, b in
            let delta = horizontal ? a.midX - b.midX : a.midY - b.midY
            if sliding && (a.size != b.size || abs(delta - shift) >= 0.5) { return false }
            let limit = sliding ? (horizontal ? a.width : a.height) / 4 : Appearance.patchSize / 2
            return abs(delta) < limit &&
                abs(edge.gap(from: a, on: screen) - edge.gap(from: b, on: screen)) < 0.5
        }
    }
}

// The Dock can slide towards the edge when entering full screen. Only follow
// the displacement shared by the entire row, never an individual icon bounce.
struct DockAlignment {
    private var resting: (screen: CGRect, edge: Edge, gap: CGFloat)?
    private var changedGap: (gap: CGFloat, since: Double)?
    private var calibration: (gap: CGFloat, since: Double, until: Double)?
    var hasRestingPosition: Bool { resting != nil }
    var calibrating: Bool { calibration != nil }
    private(set) var retreat: CGFloat = 0

    func knows(_ row: DockRow) -> Bool {
        resting?.screen == row.screen && resting?.edge == row.edge
    }

    mutating func update(_ row: DockRow, switchingSpaces: Bool,
                         calibrate: Bool = false, at now: Double = 0) -> Bool {
        let old = retreat
        retreat = 0
        guard let first = row.icons.first else { return old != 0 }
        func gap(_ icon: CGRect) -> CGFloat { row.edge.gap(from: icon, on: row.screen) }
        var baseline = gap(first)
        // Identical edges are the common case. A bouncing outlier must not
        // move the other indicators. For an even split require a majority.
        if row.icons.dropFirst().contains(where: { gap($0) != baseline }) {
            let gaps = row.icons.map(gap).sorted()
            let lower = gaps[(gaps.count - 1) / 2]
            let upper = gaps[gaps.count / 2]
            if let resting, knows(row) {
                baseline = min(upper, max(lower, resting.gap))
            } else {
                baseline = lower
            }
        }
        // Auto-hide can start before a Space notification, or without one.
        // Follow a shared retreat immediately. Measure stability throughout
        // the slide, but only accept a new resting gap once it has ended.
        if !calibrate, calibration == nil, let resting, knows(row),
           abs(resting.gap - baseline) >= 0.5 {
            let since = changedGap.flatMap { abs($0.gap - baseline) < 0.5 ? $0.since : nil } ?? now
            if switchingSpaces || now - since < 0.18 {
                changedGap = (baseline, since)
                retreat = max(0, resting.gap - baseline)
                return retreat != old
            }
        }
        changedGap = nil
        // On a new display we have no resting inset to compare against. Wait
        // for a stable gap before measuring the system dots for the first time.
        if calibrate { calibration = (baseline, now, now + DockMotion.revealLimit) }
        if let pending = calibration {
            if now < pending.until {
                if abs(pending.gap - baseline) >= 0.5 {
                    calibration = (baseline, now, pending.until)
                    return true
                }
                if now - pending.since < 0.04 { return old != 0 }
            }
            calibration = nil
            resting = (row.screen, row.edge, baseline)
        } else if !switchingSpaces {
            resting = (row.screen, row.edge, baseline)
        }
        return retreat != old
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
    private var lastRevealRetry = -Double.infinity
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

    func ready(at now: Double, policy: TrackingPolicy, revealing: Bool = false, settled: Bool = false) -> Bool {
        guard now >= retryAt else { return false }
        let elapsed = now - lastAttempt
        // A fast slide can invalidate both the first capture and its retry.
        // Give a stationary row one more chance, without renewing the budget.
        if revealing && reference == nil && elapsed >= 0.12 &&
           (now - lastRevealRetry >= 1.2 || (settled && lastAttempt == lastRevealRetry)) { return true }
        if wallpaperChangedAt != nil || reference == nil { return elapsed >= 0.6 }
        if stableCount >= 6 { return elapsed >= policy.sampleInterval * 4 }
        if stableCount >= 3 { return elapsed >= policy.sampleInterval * 2 }
        return elapsed >= policy.sampleInterval
    }

    mutating func started(at now: Double) {
        if now - lastAttempt < 0.6 && now - lastRevealRetry >= 1.2 { lastRevealRetry = now }
        lastAttempt = now
    }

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
