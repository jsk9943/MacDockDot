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

// The slow path discovers apps. The display-linked path only reads the geometry
// of previously discovered running items, with at most one read in flight.
actor DockReader {
    private var targets: [(AXUIElement, Focus)] = []
    private var lastPID: pid_t = 0
    private var lastDiscovery = -Double.infinity
    private var lastVisibilityCheck = -Double.infinity
    private let geometry = [kAXPositionAttribute, kAXSizeAttribute] as CFArray
    private let identity = [kAXSubroleAttribute, kAXIsApplicationRunningAttribute, kAXURLAttribute] as CFArray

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
            guard status == .success, let fields = raw as? [AnyObject], fields.count == 3,
                  fields[0] as? String == kAXApplicationDockItemSubrole else { continue }
            let url = fields[2] as? URL ?? (fields[2] as? String).flatMap { URL(string: $0) }
            let path = url?.standardizedFileURL.path
            let id = path.flatMap { running[$0] }
            guard (fields[1] as? Bool) ?? (id != nil) else { continue }
            active.append((item, Focus(path: path, bundleID: id)))
        }
        targets = active
        return !active.isEmpty
    }

    func read(pid: pid_t, screens: [CGRect], edge: Edge, running: [String: String], force: Bool) -> Observation {
        let now = ProcessInfo.processInfo.systemUptime
        if force || pid != lastPID || targets.isEmpty || now - lastDiscovery >= 1.2 {
            guard discover(pid, running: running) else { return .unavailable }
            lastPID = pid
            lastDiscovery = now
        }
        var icons = [CGRect]()
        var apps = [Focus]()
        for (item, focus) in targets {
            var raw: CFArray?
            var p = CGPoint.zero, s = CGSize.zero
            guard AXUIElementCopyMultipleAttributeValues(item, geometry, [], &raw) == .success,
                  let fields = raw as? [AnyObject], fields.count == 2,
                  decode(fields[0], type: .cgPoint, into: &p),
                  decode(fields[1], type: .cgSize, into: &s) else {
                lastDiscovery = -.infinity
                return .unavailable
            }
            guard s.width >= 8, s.height >= 8 else { continue }
            icons.append(CGRect(origin: p, size: s))
            apps.append(focus)
        }
        guard let first = icons.first else { return .unavailable }
        let center = CGPoint(x: first.midX, y: first.midY)
        guard let screen = screens.first(where: { $0.contains(center) }) else { return .hidden }
        let gap: CGFloat
        switch edge {
        case .bottom: gap = screen.maxY - first.maxY
        case .left: gap = first.minX - screen.minX
        case .right: gap = screen.maxX - first.maxX
        }
        guard (-4...36).contains(gap) else { return .hidden }
        if force || now - lastVisibilityCheck > 0.15 {
            let system = AXUIElementCreateSystemWide()
            AXUIElementSetMessagingTimeout(system, 0.12)
            var hit: AXUIElement?
            if AXUIElementCopyElementAtPosition(system, Float(center.x), Float(center.y), &hit) == .success,
               let hit {
                var owner: pid_t = 0
                if AXUIElementGetPid(hit, &owner) == .success, owner != pid { return .hidden }
            }
            lastVisibilityCheck = now
        }
        return .visible(DockRow(screen: screen, edge: edge, icons: icons), apps)
    }
}

private extension RGB {
    var cgColor: CGColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1).cgColor }
}

@MainActor
final class Overlay {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private let root = CALayer()
    private var layers: [(mask: CALayer, dot: CALayer)] = []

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
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    func hide() { if panel.isVisible { panel.orderOut(nil) } }

    private func circle() -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 6, height: 6)
        layer.cornerRadius = 3
        root.addSublayer(layer)
        return layer
    }

    func show(row: DockRow, native: CGFloat, options: DotOptions, palettes: [Palette],
              apps: [Focus], front: Focus?, restyle: Bool) {
        guard let primary = NSScreen.screens.first, palettes.count == row.icons.count,
              apps.count == palettes.count else { return }
        let frame = row.panelFrame(primaryHeight: primary.frame.height)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
        let inset = options.inset(from: native)
        let applyStyle = restyle || layers.count != palettes.count || !panel.isVisible
        let scale = panel.backingScaleFactor
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        while layers.count > palettes.count {
            let old = layers.removeLast()
            old.dot.removeFromSuperlayer()
            old.mask.removeFromSuperlayer()
        }
        while layers.count < palettes.count { layers.append((circle(), circle())) }
        for i in layers.indices {
            let (mask, dot) = layers[i]
            let icon = row.icons[i]
            let point = row.edge.center(of: icon, on: row.screen, inset: inset)
            dot.position = row.local(point)
            if inset != native {
                mask.position = row.local(row.edge.center(of: icon, on: row.screen, inset: native))
            }
            if applyStyle {
                let palette = palettes[i]
                let strength = options.strength(for: apps[i], front: front)
                mask.isHidden = inset == native
                mask.backgroundColor = palette.nativeBackground.cgColor
                dot.backgroundColor = palette.background.mixed(with: palette.ink, strength: strength).cgColor
                let border = palette.ink == .white ? NSColor.black : NSColor.white
                dot.borderColor = border.withAlphaComponent(0.6 * strength).cgColor
                dot.borderWidth = 1 / scale
                dot.contentsScale = scale
                mask.contentsScale = scale
            }
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}
