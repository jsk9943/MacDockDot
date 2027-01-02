import AppKit
import ApplicationServices

private func attribute(_ element: AXUIElement, _ key: String) -> AnyObject? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

private func decode<T>(_ value: AnyObject, type: AXValueType, into result: inout T) -> Bool {
    guard CFGetTypeID(value) == AXValueGetTypeID() else { return false }
    return withUnsafeMutablePointer(to: &result) {
        AXValueGetValue(value as! AXValue, type, $0)
    }
}

enum Observation {
    case visible(DockRow, [Focus])
    case hidden
    case unavailable
}

// Only a verified owner can vouch for later frames. If the provider doesn't
// implement hit testing, use geometry and periodically probe its capability.
struct DockVisibility {
    private var probeAfter = -Double.infinity
    private var missedHit = false

    func needsProbe(at now: Double) -> Bool { now >= probeAfter }
    mutating func invalidate() { probeAfter = -.infinity }

    mutating func failure(_ status: AXError, owner: pid_t?, dock: pid_t, at now: Double,
                          transition: Bool = false) -> Observation? {
        invalidate()
        if status == .noValue {
            // A moving icon can miss one hit test. Confirm on the next read.
            if missedHit { return .hidden }
            missedHit = true
            return .unavailable
        }
        missedHit = false
        if status != .notImplemented {
            guard status == .success, let owner else { return .unavailable }
            guard owner == dock else { return .hidden }
        }
        // A full-screen window can cover the Dock before its AX frames move.
        probeAfter = now + (transition && status == .success ? 0.07 : 0.15)
        return nil
    }
}

// The slow path discovers apps. The display-linked path only reads the geometry
// of previously discovered running items, with at most one read in flight.
actor DockReader {
    private var targets: [(AXUIElement, Focus)] = []
    private var lastPID: pid_t = 0
    private var lastDiscovery = -Double.infinity
    private var discoveryPID: pid_t = 0
    private var retryDiscoveryAt = -Double.infinity
    private var offscreen = false
    private var visibility = DockVisibility()
    private let geometry = [kAXPositionAttribute, kAXSizeAttribute] as CFArray
    private let identity = [kAXSubroleAttribute, kAXIsApplicationRunningAttribute, kAXURLAttribute, kAXTitleAttribute] as CFArray

    private func discover(_ pid: pid_t, running: [String: String]) -> Bool {
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock, 0.12)
        guard let lists = attribute(dock, kAXChildrenAttribute) as? [AXUIElement],
              let list = lists.first(where: { attribute($0, kAXRoleAttribute) as? String == kAXListRole }) ?? lists.first,
              let items = attribute(list, kAXChildrenAttribute) as? [AXUIElement] else { return false }

        var active = [(AXUIElement, Focus)]()
        for item in items {
            var raw: CFArray?
            AXUIElementSetMessagingTimeout(item, 0.08)
            let status = AXUIElementCopyMultipleAttributeValues(item, identity, [], &raw)
            if status == .cannotComplete { return false }
            guard status == .success, let fields = raw as? [AnyObject], fields.count == 4,
                  fields[0] as? String == kAXApplicationDockItemSubrole else { continue }
            let url = (fields[2] as? URL) ?? (fields[2] as? String).flatMap {
                $0.hasPrefix("/") ? URL(fileURLWithPath: $0) : URL(string: $0)
            }
            let path = url?.standardizedFileURL.path
            let id = path.flatMap { running[$0] }
            guard (fields[1] as? Bool) ?? (id != nil) else { continue }
            let bundleID = id ?? url.flatMap { $0.isFileURL ? Bundle(url: $0)?.bundleIdentifier : nil }
            active.append((item, Focus(path: path, bundleID: bundleID, title: fields[3] as? String)))
        }
        targets = active
        return !active.isEmpty
    }

    private func visibilityFailure(at point: CGPoint, pid: pid_t, now: Double, transition: Bool) -> Observation? {
        guard visibility.needsProbe(at: now) else { return nil }
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock, 0.12)
        var hit: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(dock, Float(point.x), Float(point.y), &hit)
        var owner: pid_t?
        var value: pid_t = 0
        if status == .success, let hit, AXUIElementGetPid(hit, &value) == .success { owner = value }
        return visibility.failure(status, owner: owner, dock: pid, at: now, transition: transition)
    }

    func read(pid: pid_t, screens: [CGRect], edge: Edge, running: [String: String], force: Bool,
              discoveryInterval: Double, transition: Bool = false, checkVisibility: Bool = false) -> Observation {
        let now = ProcessInfo.processInfo.systemUptime
        // A previous positive hit must not survive a desktop change, even if
        // its first read sees an off-screen or temporarily invalid icon.
        if checkVisibility || force || pid != lastPID { visibility.invalidate() }
        // Defer only the periodic inventory during menu and Space transitions.
        // App events, a new Dock process and invalid AX items still take priority.
        let required = force || pid != lastPID || targets.isEmpty || !lastDiscovery.isFinite
        let age = now - lastDiscovery
        // When the first icon was outside every display, check it again before
        // scanning the whole Dock. Refresh even hidden items every 30 seconds.
        let probeFirst = !required && offscreen && age >= discoveryInterval && (transition || age < 30)
        if required || (!transition && age >= discoveryInterval && !probeFirst) {
            // A stale element can survive several inventories. Let the first
            // repair run immediately, then bound retries while Dock is busy.
            if transition && !force && pid == discoveryPID && now < retryDiscoveryAt { return .unavailable }
            if pid != discoveryPID { visibility = DockVisibility() }
            discoveryPID = pid
            retryDiscoveryAt = now + 0.075
            offscreen = false
            guard discover(pid, running: running) else {
                lastDiscovery = -.infinity
                return .unavailable
            }
            lastPID = pid
            lastDiscovery = now
        }
        var icons = [CGRect]()
        var apps = [Focus]()
        var screen: CGRect?
        var checkedVisibility = false
        for (item, focus) in targets {
            var raw: CFArray?
            var p = CGPoint.zero, s = CGSize.zero
            let status = AXUIElementCopyMultipleAttributeValues(item, geometry, [], &raw)
            // A busy Dock can time out without invalidating any of its items.
            if status == .cannotComplete {
                // An overdue inventory must not depend on a hidden item that
                // stopped responding. Repair it on the next read.
                if probeFirst { lastDiscovery = -.infinity }
                return .unavailable
            }
            guard status == .success,
                  let fields = raw as? [AnyObject], fields.count == 2,
                  decode(fields[0], type: .cgPoint, into: &p),
                  decode(fields[1], type: .cgSize, into: &s) else {
                lastDiscovery = -.infinity
                return .unavailable
            }
            guard s.width >= 8, s.height >= 8 else { continue }
            let icon = CGRect(origin: p, size: s)
            let center = CGPoint(x: icon.midX, y: icon.midY)
            if let screen {
                // AX reads are sequential. A Dock crossing displays or hiding
                // halfway through the row must not publish a split layout.
                guard screen.contains(center), edge.gap(from: icon, on: screen) >= -4 else {
                    visibility.invalidate()
                    return .unavailable
                }
            } else {
                // While watching for a full-screen exit, one off-screen icon
                // is enough. Avoid an AX round trip for every remaining item.
                guard let display = screens.first(where: { $0.contains(center) }),
                      edge.gap(from: icon, on: display) >= -4 else {
                    offscreen = true
                    visibility.invalidate()
                    return .hidden
                }
                // A timeout before this point says nothing about visibility.
                offscreen = false
                if probeFirst {
                    // The Dock returned. Force exactly one fresh inventory
                    // before publishing any of the previously hidden items.
                    return read(pid: pid, screens: screens, edge: edge, running: running, force: true,
                                discoveryInterval: discoveryInterval, transition: transition)
                }
                screen = display
            }
            // A launching icon can bounce far inward. Keep its mark and
            // use the next icon at the edge to verify the Dock is visible.
            if !checkedVisibility, let screen, edge.gap(from: icon, on: screen) <= 36 {
                if let failure = visibilityFailure(at: center, pid: pid, now: now, transition: transition) { return failure }
                checkedVisibility = true
            }
            icons.append(icon)
            apps.append(focus)
        }
        guard let screen, checkedVisibility else { return icons.isEmpty ? .unavailable : .hidden }
        retryDiscoveryAt = -.infinity
        return .visible(DockRow(screen: screen, edge: edge, icons: icons), apps)
    }
}

@MainActor
final class Overlay {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private let root = CALayer()
    private var layers: [(mask: CALayer, indicator: IndicatorLayer)] = []

    init() {
        let view = NSView()
        view.layer = root
        view.wantsLayer = true
        panel.contentView = view
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary,
                                    .stationary, .ignoresCycle]
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        for layer in layers { layer.mask.contents = nil }
    }

    private func makeLayers() -> (mask: CALayer, indicator: IndicatorLayer) {
        let mask = CALayer()
        let indicator = IndicatorLayer()
        root.addSublayer(mask)
        root.addSublayer(indicator.shape)
        return (mask, indicator)
    }

    func show(row: DockRow, native: CGFloat, options: DotOptions, appearance: Appearance,
              apps: [Focus], front: Focus?, restyle: Bool, previous: [Int?]?,
              projection: DockProjection?, bridgeJump: Bool, retreat: CGFloat = 0) {
        guard let primary = NSScreen.screens.first, appearance.patches.count == row.icons.count,
              apps.count == row.icons.count else { return }
        let frame = row.panelFrame(primaryHeight: primary.frame.height)
        let changedScreen = panel.frame != frame
        if changedScreen {
            for layer in layers { layer.indicator.shape.removeAnimation(forKey: "position") }
            panel.setFrame(frame, display: false)
        }
        let inset = options.inset(from: native) - retreat
        let maskInset = native - retreat
        let applyStyle = restyle || changedScreen || layers.count != apps.count || !panel.isVisible
        let scale = panel.backingScaleFactor
        let active = applyStyle ? front?.index(in: apps) : nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if let previous, !layers.isEmpty {
            let old = layers
            let keep = Set(previous.compactMap { $0 })
            for i in old.indices where !keep.contains(i) {
                old[i].mask.removeFromSuperlayer()
                old[i].indicator.shape.removeFromSuperlayer()
            }
            layers = previous.map { index in
                if let index, old.indices.contains(index) { return old[index] }
                return makeLayers()
            }
        }
        while layers.count > apps.count {
            let old = layers.removeLast()
            old.indicator.shape.removeFromSuperlayer()
            old.mask.removeFromSuperlayer()
        }
        while layers.count < apps.count { layers.append(makeLayers()) }
        let canvas = row.canvas
        let visible = panel.isVisible
        let motionEnabled = applyStyle && visible && !changedScreen &&
            options.animatesFocus(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let horizontal = row.edge == .bottom
        for i in layers.indices {
            let (mask, indicator) = layers[i]
            let dot = indicator.shape
            let icon = row.icons[i]
            // The native-dot cover and the custom mark must move together.
            let offset = projection?.offset(for: icon, at: i) ?? 0
            let along = horizontal ? icon.midX + offset - canvas.minX : canvas.maxY - icon.midY - offset
            let position = horizontal ? CGPoint(x: along, y: inset)
                : CGPoint(x: row.edge == .left ? inset : canvas.width - inset, y: along)
            if dot.position != position {
                let old = dot.position
                let delta = horizontal ? abs(old.x - position.x) : abs(old.y - position.y)
                // Only bridge a discrete jump during a Dock rearrangement.
                // Continuous movement is driven directly by the display link.
                if bridgeJump && !changedScreen && visible && !dot.bounds.isEmpty && (6...80).contains(delta) {
                    let animation = CABasicAnimation(keyPath: "position")
                    animation.fromValue = dot.presentation()?.position ?? old
                    animation.toValue = position
                    animation.duration = 0.075
                    animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    dot.add(animation, forKey: "position")
                } else if dot.animation(forKey: "position") != nil {
                    dot.removeAnimation(forKey: "position")
                }
                dot.position = position
            }
            mask.position = horizontal ? CGPoint(x: along, y: maskInset)
                : CGPoint(x: row.edge == .left ? maskInset : canvas.width - maskInset, y: along)
            if applyStyle {
                let ink = appearance.ink(at: i, perIcon: options.perIconContrast)
                let style = Mark(active: active == i, edge: row.edge, ink: ink,
                                 options: options, hasFocus: front != nil)
                mask.isHidden = appearance.patches[i] == nil
                mask.bounds = CGRect(x: 0, y: 0, width: Appearance.patchSize, height: Appearance.patchSize)
                mask.contentsScale = scale
                mask.contents = appearance.patches[i]
                indicator.apply(style, scale: scale, motionEnabled: motionEnabled)
            }
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}

// Each icon keeps its own role across Dock reordering. A role change can be
// visible even when both roles have identical bounds and colors.
final class IndicatorLayer {
    let shape = CAShapeLayer()
    private var style: IndicatorStyle?
    private var active = false

    init() {
        shape.fillRule = .evenOdd
        shape.lineJoin = .round
        shape.shadowOffset = .zero
        shape.shadowRadius = 1.5
    }

    // Call with implicit layer actions disabled, both in the Dock and the preview.
    func apply(_ mark: Mark, scale: CGFloat, motionEnabled: Bool) {
        let sameStyle = style == mark.style
        let transition = motionEnabled && sameStyle && active != mark.active
        let bounds = CGRect(origin: .zero, size: mark.size)
        let path = mark.path
        let fill = mark.color.cgColor
        let stroke = mark.border?.cgColor
        let width = mark.lineWidth(scale: scale)

        if transition {
            // Reversals start at the current presentation, not the previous target.
            let source = shape.presentation() ?? shape
            var changes = [CAAnimation]()
            func change(_ key: String, _ from: Any, _ to: Any) {
                let animation = CABasicAnimation(keyPath: key)
                animation.fromValue = from
                animation.toValue = to
                animation.duration = DotOptions.transitionDuration
                animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 0.65, 0.32, 1)
                changes.append(animation)
            }
            func pulse(_ key: String, from: CGFloat, peak: CGFloat, end: CGFloat) {
                let animation = CAKeyframeAnimation(keyPath: key)
                animation.values = [from, peak, end]
                animation.keyTimes = [0, 0.38, 1]
                animation.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
                animation.duration = DotOptions.transitionDuration
                changes.append(animation)
            }

            switch mark.style {
            case .standard, .minimal:
                // Change path and bounds together so the center stays under the icon.
                change("bounds", source.bounds, bounds)
                change("path", source.path ?? path, path)
                if source.lineWidth != width { change("lineWidth", source.lineWidth, width) }
            case .classic:
                pulse("transform.scale", from: source.transform.m11, peak: mark.active ? 1.2 : 0.8, end: 1)
            case .neon:
                change("shadowColor", source.shadowColor ?? fill, fill)
                pulse("shadowRadius", from: source.shadowRadius, peak: mark.active ? 3.5 : 0.5, end: 1.5)
                pulse("shadowOpacity", from: CGFloat(source.shadowOpacity), peak: mark.active ? 1 : 0.3, end: 0.9)
            case .ring, .diamond:
                let start = mark.path(active: active, forAnimation: true)
                let current = source.path == shape.path ? start : source.path ?? start
                change("path", current, mark.path(active: mark.active, forAnimation: true))
            }
            change("fillColor", source.fillColor ?? fill, fill)
            change("opacity", source.opacity, Float(mark.opacity))
            if let stroke { change("strokeColor", source.strokeColor ?? stroke, stroke) }
            let group = CAAnimationGroup()
            group.animations = changes
            group.duration = DotOptions.transitionDuration
            shape.add(group, forKey: "focus")
        } else if !motionEnabled || !sameStyle || shape.bounds != bounds {
            shape.removeAnimation(forKey: "focus")
        }
        style = mark.style
        active = mark.active
        shape.bounds = bounds
        shape.path = path
        shape.fillColor = fill
        shape.opacity = Float(mark.opacity)
        shape.strokeColor = stroke
        shape.lineWidth = width
        shape.shadowColor = mark.glow ? fill : nil
        shape.shadowOpacity = mark.glow ? 0.9 : 0
        shape.shadowPath = mark.glow ? path : nil
        shape.contentsScale = scale
    }
}
