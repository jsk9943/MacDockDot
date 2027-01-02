import Foundation
import AppKit
import ServiceManagement
import CoreGraphics
import ApplicationServices

var count = 0
func check(_ value: Bool, _ label: String) {
    guard value else { fatalError("FAIL: \(label)") }
    count += 1
}

check(Ink.contrasting(0) == .white, "black background")
check(Ink.contrasting(1) == .black, "white background")
check(Ink.contrasting(0.18, previous: .white) == .white, "white retained")
check(Ink.contrasting(0.18, previous: .black) == .black, "black retained")
check(Ink.contrasting(0.2, previous: .white) == .black, "upper threshold")
check(Ink.contrasting(0.16, previous: .black) == .white, "lower threshold")

func render(_ row: DockRow, scale: Int, radius: CGFloat, depth: CGFloat) -> Samples {
    let strip = row.strip
    let w = Int(strip.width) * scale, h = Int(strip.height) * scale
    var data = [UInt8](repeating: 255, count: w * h * 4)
    let centers = row.centers(inset: depth)
    for y in 0..<h {
        for x in 0..<w {
            let px = strip.minX + (CGFloat(x) + 0.5) / CGFloat(scale)
            let py = strip.minY + (CGFloat(y) + 0.5) / CGFloat(scale)
            let dark = row.edge == .bottom ? px < strip.midX : py < strip.midY
            let mark = centers.contains { hypot($0.x - px, $0.y - py) < radius }
            let l: UInt8 = dark != mark ? 20 : 235
            for channel in 0..<3 { data[(y*w+x)*4+channel] = l }
        }
    }
    let provider = CGDataProvider(data: Data(data) as CFData)!
    let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
        bytesPerRow: w*4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    return Samples(image: image, rect: strip)!
}

let screen = CGRect(x: -1600, y: -240, width: 1600, height: 900)
for edge in [Edge.bottom, .left, .right] {
    let icons: [CGRect] = [0, 1].map { i in
        let v = CGFloat(200 + 54*i)
        let x = edge == .bottom ? screen.minX + v : (edge == .left ? screen.minX : screen.maxX - 48)
        let y = edge == .bottom ? screen.maxY - 48 : screen.minY + v
        return CGRect(x: x, y: y, width: 48, height: 48)
    }
    let row = DockRow(screen: screen, edge: edge, icons: icons)
    check(row.panelFrame(primaryHeight: 1000).maxY == 1000 - row.canvas.minY, "panel origin")
    for scale in 1...2 {
        for depth: CGFloat in [5, 8, 11.5, 14] {
            let samples = render(row, scale: scale, radius: 2, depth: depth)
            let values = samples.brightness(row: row, inset: depth)
            let local = samples.appearance(row: row, native: depth, brightness: values, previous: nil, coverNative: false)
            check(local.iconInks == [.white, .black], "independent contrast on each edge and scale")
            let inset = samples.nativeInset(for: row) ?? -100
            check(abs(inset - depth) <= 1, "automatic position \(edge) \(scale) \(depth) -> \(inset)")
            let overlay = render(row, scale: scale, radius: 10.5, depth: depth)
            for (i,p) in row.centers(inset: depth).enumerated() {
                let light = overlay.sample(at: p, edge: edge)
                check(Ink.contrasting(light) == (i == 0 ? .white : .black), "background ignores overlay")
                let local = row.local(p)
                let panel = row.panelFrame(primaryHeight: 1000)
                check(panel.minX + local.x == p.x && panel.minY + local.y == 1000 - p.y, "coordinate round trip")
            }
        }
        let flat = render(row, scale: scale, radius: 0, depth: 8)
        check(flat.nativeInset(for: row) == nil, "no native mark")
    }
}
let finder = Focus(path: "/System/Library/CoreServices/Finder.app", bundleID: "com.apple.finder")
let browser = Focus(path: "/Applications/Web.app", bundleID: "test.web")
var options = DotOptions(contrast: 85, offset: 1.5, dimBackground: true)
let running = [finder, browser]
check(finder.index(in: running) == 0 && browser.index(in: running) == 1, "switch active app")
check(Focus(path: nil, bundleID: "com.apple.finder").index(in: running) == 0, "bundle fallback")
check(Focus(path: browser.path, bundleID: nil).index(in: running) == 1, "path fallback")
check(Focus(path: nil, bundleID: nil, title: "web").index(in: running) == 1, "unique name fallback")
check(browser.index(in: [browser, browser]) == nil, "ambiguous identities")
check(finder.index(in: [browser]) == nil, "no spurious foreground")
check(Focus(path: nil, bundleID: "other", title: "Web").index(in: running) == nil, "conflicting identifiers")
check(options.strength(background: false) == 0.85, "foreground full strength")
check(options.strength(background: true) == 0.425, "background half")
options.dimBackground = false
check(options.strength(background: true) == 0.85, "equal when disabled")
check(options.inset(from: 8) == 9.5, "half-point position")
options.offset = -12
check(options.inset(from: 8) == 3.5, "outer edge limit")
options.offset = 12
check(options.inset(from: 8) == 18.5, "inner edge limit")
for diameter in stride(from: 3.0, through: 10.0, by: 0.5) {
    options.diameter = diameter
    for edge in [Edge.left, .bottom, .right] {
        let front = Mark(active: true, edge: edge, ink: .white, options: options)
        let back = Mark(active: false, edge: edge, ink: .white, options: options)
        check(back.size == CGSize(width: diameter, height: diameter), "dot diameter")
        check(front.color == back.color && front.size != back.size, "distinguish even with dimming off")
        check((edge == .bottom ? front.size.width : front.size.height) > diameter, "bar direction")
    }
    check(options.insetRange.lowerBound > diameter/2 && options.insetRange.upperBound < 22-diameter/2, "no clipping")
}
options.diameter = 7.5
for style in IndicatorStyle.allCases {
    var look = DotOptions(mode: .manual, style: style, activeColor: RGB(0x0157F0), backgroundColor: RGB(0xF56A10))
    for edge in [Edge.left, .bottom, .right] {
        for diameter in [3.0, 6.5, 10.0] {
            look.diameter = diameter
            for active in [false, true] {
                let mark = Mark(active: active, edge: edge, ink: .black, options: look)
                let other = Mark(active: active, edge: edge, ink: .white, options: look)
                check(mark.color == other.color, "manual color ignores background")
                check(RGB(mark.color) == (active ? look.activeColor : look.backgroundColor), "color by role")
                check(mark.opacity == (active ? 1 : 0.5), "manual dimming")
                check(mark.glow == (style == .neon), "glow preset")
                check(mark.path.boundingBoxOfPath == CGRect(origin: .zero, size: mark.size), "path fits layer")
                let center = CGPoint(x: mark.size.width / 2, y: mark.size.height / 2)
                let hollow = !active && (style == .diamond || style == .ring)
                check(mark.path.contains(center, using: .evenOdd) != hollow, "center fill by role")
                let depth = edge == .bottom ? mark.size.height : mark.size.width
                check(depth + mark.lineWidth(scale: 1) <= 2 * look.insetRange.lowerBound, "within Dock strip")
                if style == .minimal {
                    check(edge == .bottom ? mark.size.width > depth : mark.size.height > depth, "minimal orientation")
                }
            }
        }
    }
    look.showBorder = false
    look.contrast = 0
    let off = Mark(active: true, edge: .left, ink: .black, options: look)
    check(off.border == nil && off.lineWidth(scale: 2) == 0 && off.opacity == 0, "disable border and opacity")
}
let mixed = DotOptions(activeSource: .custom)
check(Mark(active: true, edge: .bottom, ink: .black, options: mixed).color == mixed.activeColor.color,
      "override active color in automatic mode")
check(Mark(active: false, edge: .bottom, ink: .black, options: mixed).color != mixed.activeColor.color,
      "retain automatic background color")
check(DotOptions(diameter: 10, barLength: 6).length > 10, "bar remains distinct after size increase")
check(DotOptions(barLength: 15.5).length == 15.5, "user bar length")
for edge in [Edge.bottom, .left, .right] {
    for style in [IndicatorStyle.standard, .minimal] {
        let mark = Mark(active: true, edge: edge, ink: .white, options: DotOptions(style: style, barLength: 20))
        check((edge == .bottom ? mark.size.width : mark.size.height) == 20, "20pt bar")
    }
}
check(DotOptions(diameter: 10).length == 20, "automatic bar up to 20")
check(DotOptions(barLength: 24).length == 20, "rendering limit")
check(DotOptions().animatesFocus(reduceMotion: false), "animate by default")
check(!DotOptions().animatesFocus(reduceMotion: true), "honor Reduce Motion")
check(!DotOptions(animateFocus: false).animatesFocus(reduceMotion: false), "disable app switching animation")
func pathCommands(_ path: CGPath) -> [CGPathElementType] {
    var commands = [CGPathElementType]()
    path.applyWithBlock { commands.append($0.pointee.type) }
    return commands
}
for style in IndicatorStyle.allCases {
    let look = DotOptions(mode: .manual, style: style, barLength: 20)
    check(look.animatesFocus(reduceMotion: false), "support every style")
    for edge in [Edge.bottom, .left, .right] {
        let indicator = IndicatorLayer()
        let layer = indicator.shape
        let idle = Mark(active: false, edge: edge, ink: .white, options: look)
        let active = Mark(active: true, edge: edge, ink: .white, options: look)
        if style == .ring || style == .diamond {
            check(pathCommands(idle.path(active: false, forAnimation: true)) ==
                  pathCommands(active.path(active: true, forAnimation: true)), "matching interior paths")
        } else {
            check(pathCommands(idle.path) == pathCommands(active.path), "matching paths")
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        indicator.apply(idle, scale: 2, motionEnabled: true)
        check(layer.animation(forKey: "focus") == nil, "first appearance is immediate")
        indicator.apply(active, scale: 2, motionEnabled: true)
        let group = layer.animation(forKey: "focus") as? CAAnimationGroup
        let changes = group?.animations as? [CAPropertyAnimation] ?? []
        let keys = Set(changes.compactMap { $0.keyPath })
        check(group?.duration == 0.16 && keys.isSuperset(of: ["fillColor", "opacity", "strokeColor"]),
              "synchronized color transition")
        switch style {
        case .standard, .minimal:
            check(keys.isSuperset(of: ["bounds", "path"]), "resize about center")
        case .classic:
            check(keys.contains("transform.scale"), "pulse the dot")
        case .neon:
            check(keys.isSuperset(of: ["shadowColor", "shadowOpacity", "shadowRadius"]), "animate glow")
        case .ring, .diamond:
            check(keys.contains("path") && idle.path != active.path, "animate the interior")
            if style == .diamond {
                let contour = pathCommands(active.path(active: true, forAnimation: true))
                check(contour.filter { $0 == .addLineToPoint }.count == 8, "explicit closing edges during collapse")
            }
        }
        check(layer.bounds.size == active.size && layer.path == active.path, "final geometry on each edge")
        indicator.apply(active, scale: 2, motionEnabled: true)
        check(layer.animation(forKey: "focus") != nil, "restyle preserves transition")
        indicator.apply(idle, scale: 2, motionEnabled: true)
        check(layer.animationKeys() == ["focus"] && layer.bounds.size == idle.size, "rapid reversal replaces animation")
        indicator.apply(active, scale: 2, motionEnabled: false)
        check(layer.animation(forKey: "focus") == nil && layer.bounds.size == active.size, "immediate when disabled")
        indicator.apply(active, scale: 2, motionEnabled: true)
        check(layer.animation(forKey: "focus") == nil, "unchanged roles do not animate")
        indicator.apply(idle, scale: 2, motionEnabled: true)
        let next = DotOptions(style: style == .ring ? .classic : .ring)
        indicator.apply(Mark(active: false, edge: edge, ink: .white, options: next), scale: 2, motionEnabled: true)
        check(layer.animation(forKey: "focus") == nil, "style switch cancels the previous effect")
        CATransaction.commit()
    }
}
let normal = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -900, y: 610, width: 48, height: 48), CGRect(x: -840, y: 610, width: 48, height: 48)])
let enlarged = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -920, y: 586, width: 72, height: 72), CGRect(x: -838, y: 610, width: 48, height: 48)])
check(normal.panelFrame(primaryHeight: 900) == enlarged.panelFrame(primaryHeight: 900), "fixed overlay on zoom")
check(normal.strip != enlarged.strip, "only capture varies")
let samples = render(normal, scale: 2, radius: 2, depth: 8)
let brightness = samples.brightness(row: normal, inset: 14.5)
let colors = samples.appearance(row: normal, native: 8, brightness: brightness, previous: nil, coverNative: true)
check(colors.ink == .black && colors.patches.count == 2, "one ink for opposite backgrounds")
check(colors.ink(at: 0, perIcon: false) == .black && colors.ink(at: 0, perIcon: true) == .white &&
      colors.ink(at: 1, perIcon: true) == .black, "switch scope from the same capture")
let borderline = samples.appearance(row: normal, native: 8, brightness: [0.18, 0.18],
                                    previous: colors, coverNative: false)
check(borderline.iconInks == [.white, .black] && borderline.ink == .black, "independent hysteresis")
check(Appearance.manual(count: 2).patches.allSatisfy { $0 == nil }, "manual mode has no pixels")
let disabled = samples.appearance(row: normal, native: 8, brightness: brightness, previous: nil, coverNative: false)
check(disabled.patches.allSatisfy { $0 == nil }, "no mask when native indicators are disabled")
for ink in [Ink.black, .white] {
    let defaults = DotOptions()
    let active = Mark(active: true, edge: .bottom, ink: ink, options: defaults)
    let background = Mark(active: false, edge: .bottom, ink: ink, options: defaults)
    check(active.color.redComponent == (ink == .white ? 1 : 0), "solid active mark")
    check(background.color != active.color && background.opacity == 1, "uniform background shade")
    check(Mark(active: true, edge: .left, ink: ink, options: DotOptions(contrast: 0)).opacity == 0, "hidden at zero")
}

// Restore a native dot on a two-axis gradient. The old solid mask cannot
// reconstruct this gradient, especially at the bottom highlight.
for edge in [Edge.bottom, .left, .right] {
    for scale in 1...2 {
        let w = 44 * scale, h = 44 * scale
        let center = CGPoint(x: 22, y: 22)
        var data = [UInt8](repeating: 255, count: w*h*4)
        func reference(_ x: Int, _ y: Int) -> UInt8 { UInt8(20 + x + y) }
        for y in 0..<h {
            for x in 0..<w {
                let distance = hypot((Double(x)+0.5)/Double(scale)-22, (Double(y)+0.5)/Double(scale)-22)
                // Simulate a long bar covering the former ±9pt sample points.
                let along = abs(Double(edge == .bottom ? x : y) / Double(scale) - 22)
                let gray = distance < 2.8 || (8...10).contains(along) ? UInt8(0) : reference(x, y)
                for c in 0...2 { data[(y*w+x)*4+c] = gray }
            }
        }
        let provider = CGDataProvider(data: Data(data) as CFData)!
        let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let source = Samples(image: image, rect: CGRect(x: 0, y: 0, width: 44, height: 44))!
        let patch = source.patch(at: center, edge: edge)!
        let pixels = patch.dataProvider!.data! as Data
        let side = patch.width
        var error = 0
        for y in 0..<side {
            for x in 0..<side {
                let a = (w-side)/2+x, b = (h-side)/2+y
                let offset = 4*(y*side+x)
                let actual = Int(pixels[offset]) + Int(data[4*(b*w+a)]) * (255-Int(pixels[offset+3])) / 255
                error = max(error, abs(actual-Int(reference(a,b))))
            }
        }
        check(error <= 2, "native dot restoration on gradient \(edge) \(scale)x error=\(error)")
    }
}
let suite = "MacDockDots.Test." + UUID().uuidString
let prefs = UserDefaults(suiteName: suite)!
check(DotOptions.load(from: prefs) == DotOptions(), "default values")
MainActor.assumeIsolated {
    let writer = OptionWriter(prefs)
    var displayed = DotOptions()
    for value in 10...90 {
        let old = displayed
        displayed.contrast = value
        writer.update(displayed, from: old)
    }
    check(prefs.object(forKey: "dotContrast") == nil, "slider writes are deferred")
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4))
    check(prefs.integer(forKey: "dotContrast") == 90 && prefs.object(forKey: "dotOffset") == nil,
          "persist final slider value only")
    let old = displayed
    displayed.offset = 3
    writer.update(displayed, from: old)
    displayed.perIconContrast = true
    displayed.animateFocus = false
    writer.update(displayed, from: old)
    check(DotOptions.load(from: prefs) == displayed, "discrete choice flushes all pending changes")
    displayed.diameter = 9
    writer.update(displayed, from: writer.saved)
    writer.flush(displayed)
    check(DotOptions.load(from: prefs) == displayed, "flush before quit")
    DotOptions.clear(prefs)
    writer.flush(displayed)
    check(DotOptions.load(from: prefs) == DotOptions(), "termination after removal cannot restore settings")
}
prefs.set(-3, forKey: "dotOffset")
check(DotOptions.load(from: prefs).offset == -3, "migrate 1.0")
options.offset = 3.5
options.contrast = 0
options.save(to: prefs)
check(DotOptions.load(from: prefs) == options, "settings round trip including zero")
prefs.removePersistentDomain(forName: suite)
// A silent or already-dismissed OS prompt must never leave the button inert.
var opened = [URL]()
var prompted = 0
let direct = DockAccess.request(open: { opened.append($0); return true }, prompt: { prompted += 1 })
check(direct && prompted == 1 && opened == [DockAccess.accessibility], "open settings even without a system dialog")
check(opened[0].query == "Privacy_Accessibility", "correct accessibility pane")
opened.removeAll()
let fallback = DockAccess.request(open: { opened.append($0); return $0 == DockAccess.privacy }, prompt: {})
check(fallback && opened == [DockAccess.accessibility, DockAccess.privacy], "privacy fallback")
check(!DockAccess.request(open: { _ in false }, prompt: {}), "manual guidance when Settings is unavailable")
let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
check(DockAccess.options(prompt: false)[promptKey] == nil, "polling must not prompt")
check(DockAccess.options(prompt: true)[promptKey] as? Bool == true, "prompt on click")
#if HAS_AX_TARGET
if #available(macOS 27.3, *) {
    for prompt in [false, true] {
        let key = kAXTrustedCheckOptionTargetBundleIdentifier as String
        check(DockAccess.options(prompt: prompt)[key] as? String == "com.apple.dock", "only the Dock target")
    }
}
#endif
// Exercise login and uninstall logic without registering anything on the host.
var loginState: SMAppService.Status = .notRegistered
var registrations = 0
var removals = 0
let login = LoginItem(status: { loginState }, register: {
    registrations += 1
    loginState = .enabled
}, unregister: {
    removals += 1
    loginState = .notRegistered
})
let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let temporary = URL(fileURLWithPath: "/private/tmp/AppTranslocation/Example.app")
do {
    _ = try login.setEnabled(true, location: temporary)
    check(false, "temporary mount must not be registered")
} catch { check(registrations == 0, "blocked temporary login") }
for path in [".build/installer.abc/volume/MacDockDots.app", "previous.bundle-backup"] {
    do {
        try login.setEnabled(true, location: local.appendingPathComponent(path))
        check(false, "must reject staging or backup")
    } catch LoginItem.Failure.temporaryLocation {
        check(registrations == 0, "never register a staged copy")
    }
}
let denied = NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))
let duplicate = NSError(domain: SMAppServiceErrorDomain, code: kSMErrorAlreadyRegistered)
check(LoginItem.registrationConflict(denied), "EPERM recovery")
check(LoginItem.registrationConflict(duplicate), "duplicate recovery")
check(!LoginItem.registrationConflict(NSError(domain: SMAppServiceErrorDomain, code: kSMErrorLaunchDeniedByUser)),
      "do not suggest removing a consent decision")
var attempts = 0
var conflicting = LoginItem(status: { loginState }, register: {
    attempts += 1
    throw denied
}, unregister: { check(false, "never remove an existing login item on registration error") })
do {
    try conflicting.setEnabled(true, location: local)
    check(false, "EPERM must not appear as enabled")
} catch {
    check(error as NSError == denied && attempts == 1, "propagate unresolved error once")
}
for updated in [SMAppService.Status.enabled, .requiresApproval] {
    loginState = .notRegistered
    conflicting.register = { loginState = updated; throw duplicate }
    check(try conflicting.setEnabled(true, location: local) == updated, "use actual macOS registration state")
}
loginState = .notRegistered
check(try login.setEnabled(true, location: local) == .enabled, "enable login")
check(try login.setEnabled(true, location: local) == .enabled && registrations == 1, "idempotent registration")
loginState = .requiresApproval
check(try login.setEnabled(true, location: local) == .requiresApproval && registrations == 1, "approval pending")
check(try login.setEnabled(false) == .notRegistered && removals == 1, "cancel registration")
check(try login.setEnabled(false) == .notRegistered && removals == 1, "idempotent removal")

let folder = local.appendingPathComponent(".build/restore-check-" + UUID().uuidString)
let migration = ReinstallSettings(url: folder.appendingPathComponent("reinstall.json"))
defer {
    prefs.removePersistentDomain(forName: suite)
    try? FileManager.default.removeItem(at: folder)
}
let languages = LanguageStore(preferences: prefs)
check(languages.selection == .korean, "Korean by default")
prefs.set("invalid", forKey: LanguageStore.key)
check(LanguageStore(preferences: prefs).selection == .korean, "unknown language falls back to Korean")
var changes = 0
languages.onChange = { changes += 1 }
languages.selection = .english
languages.selection = .english
check(changes == 1 && LanguageStore(preferences: prefs).selection == .english, "persist language and refresh once")
let legacy = Data(#"{"contrast":76,"diameter":8.5,"offset":-2.5,"dimBackground":false}"#.utf8)
let old = try JSONDecoder().decode(DotOptions.self, from: legacy)
check(old == DotOptions(contrast: 76, diameter: 8.5, offset: -2.5, dimBackground: false), "1.4 backup defaults")
let custom = DotOptions(contrast: 76, diameter: 8.5, offset: -2.5, dimBackground: false,
                        mode: .manual, style: .diamond, activeColor: RGB(0), backgroundColor: RGB(0xFA7127),
                        activeSource: .accent, showBorder: false, barLength: 20, perIconContrast: true, animateFocus: false)
try migration.prepare(custom)
let savedData = try Data(contentsOf: migration.url)
let keys = try JSONSerialization.jsonObject(with: savedData) as! [String: Any]
check(Set(keys.keys) == Set(["contrast", "diameter", "offset", "dimBackground", "mode", "style",
                              "activeColor", "backgroundColor", "activeSource", "showBorder", "barLength", "perIconContrast",
                              "animateFocus"]), "display preferences only")
try migration.restoreIfNeeded(prefs)
check(DotOptions.load(from: prefs) == custom, "fill all missing display preferences")
check(!FileManager.default.fileExists(atPath: migration.url.path), "one time migration")
try migration.prepare(custom)
prefs.set(0, forKey: "dotContrast")
prefs.removeObject(forKey: "dotOffset")
try migration.restoreIfNeeded(prefs)
check(DotOptions.load(from: prefs).contrast == 0 && DotOptions.load(from: prefs).offset == -2.5, "preserve explicit zero")
try migration.prepare(DotOptions(barLength: 20.5))
do {
    try migration.restoreIfNeeded(prefs)
    check(false, "reject bar length above 20")
} catch { check(DotOptions.load(from: prefs).barLength == 20, "retain length at upper limit") }
try migration.prepare(DotOptions(contrast: 101))
do {
    try migration.restoreIfNeeded(prefs)
    check(false, "reject corrupt backup")
} catch { check(DotOptions.load(from: prefs).contrast == 0, "invalid data cannot change settings") }
try migration.prepare(custom)
let failing = LoginItem(status: { .enabled }, register: {}, unregister: { throw LoginItem.Failure.unchanged })
do {
    try migration.prepareRemoval(login: failing, preferences: prefs)
    check(false, "unregister failure must abort removal")
} catch {
    check(FileManager.default.fileExists(atPath: migration.url.path), "failed removal keeps backup")
    check(prefs.object(forKey: "dotOffset") != nil, "failed removal keeps preferences")
}
prefs.set(true, forKey: PermissionMonitor.setupKey)
prefs.set(true, forKey: PermissionMonitor.signingCheckKey)
prefs.set(true, forKey: "SUHasLaunchedBefore")
prefs.set("untouched", forKey: "unrelated")
loginState = .enabled
try migration.prepareRemoval(login: login, preferences: prefs)
check(prefs.object(forKey: LanguageStore.key) == nil, "removal resets app language")
check(loginState == .notRegistered && removals == 2, "uninstall cancels login")
check(DotOptions.load(from: prefs) == DotOptions(), "reset defaults")
check(prefs.string(forKey: "unrelated") == "untouched", "limit removal to owned preferences")
check(!FileManager.default.fileExists(atPath: migration.url.path), "remove backup too")
check(PrivacyRepair.dock.arguments == ["reset", "Accessibility", "local.macdockdots.app"], "AX limited to this application")
check(PrivacyRepair.screen.arguments == ["reset", "ScreenCapture", "local.macdockdots.app"], "screen limited to this application")

// A saved onboarding choice never substitutes for a current permission check.
check(prefs.object(forKey: PermissionMonitor.setupKey) == nil, "full removal resets permission onboarding")
check(prefs.object(forKey: PermissionMonitor.signingCheckKey) == nil, "removal resets signing migration")
var setup = PermissionMonitor(preferences: prefs, version: "1.5.3")
check(!setup.setupCompleted, "new installation")
check(!setup.check(dock: .checking, screen: false, mode: .automatic).showGuide, "wait for Dock probe")
let firstDenial = setup.check(dock: .missing, screen: false, mode: .automatic)
check(firstDenial.showGuide && !firstDenial.authorized && firstDenial.warning == nil, "initial setup once")
check(!setup.check(dock: .missing, screen: false, mode: .automatic).showGuide, "no repeat on same launch")
prefs.set(true, forKey: "SUHasLaunchedBefore")
setup = PermissionMonitor(preferences: prefs, version: "1.5.3")
check(!setup.setupCompleted, "Later does not mark setup complete on next launch")
check(setup.check(dock: .ready, screen: false, mode: .automatic).showGuide, "initial screen prompt")
let manualAccess = setup.check(dock: .ready, screen: false, mode: .manual)
check(manualAccess.authorized && manualAccess.warning == nil && setup.setupCompleted, "manual completes with Dock only")

var restarted = PermissionMonitor(preferences: prefs, version: "1.5.3")
check(restarted.setupCompleted, "remember setup across launches")
for dock in [DockAccess.State.checking, .waiting, .missing, .waiting, .denied] {
    let result = restarted.check(dock: dock, screen: true, mode: .automatic)
    check(!result.showGuide && !result.authorized && result.warning == nil, "no alerts on transient Dock failures")
}
let dockFailure = restarted.check(dock: .denied, screen: true, mode: .automatic)
check(dockFailure.updateNotice == nil, "fresh 1.5.3 install never gets an upgrade notice after onboarding")
check(!dockFailure.showGuide && !dockFailure.authorized && dockFailure.warning == .dock, "confirmed Dock warning only")
check(restarted.check(dock: .ready, screen: false, mode: .automatic).warning == nil, "confirm each issue independently")
let screenFailure = restarted.check(dock: .ready, screen: false, mode: .automatic)
check(!screenFailure.showGuide && !screenFailure.authorized && screenFailure.warning == .screen, "confirmed screen warning")
let recovered = restarted.check(dock: .ready, screen: true, mode: .automatic)
check(recovered.authorized && !recovered.showGuide && recovered.warning == nil, "clear immediately on recovery")
// Versions before 1.5.3 only recorded a launch in Sparkle.
try migration.clear(prefs)
prefs.set(true, forKey: "SUHasLaunchedBefore")
var previousInstall = PermissionMonitor(preferences: prefs, version: "1.5.3")
let upgraded = previousInstall.check(dock: .missing, screen: false, mode: .automatic)
check(!upgraded.authorized && !upgraded.showGuide && upgraded.updateNotice == nil, "wait for confirmed failure")
let confirmed = previousInstall.check(dock: .missing, screen: false, mode: .automatic)
check(confirmed.warning == .dock && confirmed.updateNotice == .dock && !confirmed.showGuide, "legacy upgrade notice")
check(previousInstall.check(dock: .missing, screen: false, mode: .automatic).updateNotice == nil, "only once")
var afterLater = PermissionMonitor(preferences: prefs, version: "1.5.3")
_ = afterLater.check(dock: .ready, screen: false, mode: .automatic)
let changedIssue = afterLater.check(dock: .ready, screen: false, mode: .automatic)
check(changedIssue.warning == .screen && changedIssue.updateNotice == nil, "Later persists across issues and restarts")

func existingInstall(version: String = "1.5.3") -> PermissionMonitor {
    prefs.set(true, forKey: PermissionMonitor.setupKey)
    prefs.removeObject(forKey: PermissionMonitor.signingCheckKey)
    return PermissionMonitor(preferences: prefs, version: version)
}

var screenUpgrade = existingInstall()
for dock in [DockAccess.State.checking, .waiting, .missing, .ready] {
    let probe = screenUpgrade.check(dock: dock, screen: false, mode: .automatic)
    check(probe.updateNotice == nil && !probe.showGuide, "wait through transient or changing issues")
}
check(screenUpgrade.check(dock: .ready, screen: false, mode: .automatic).updateNotice == .screen,
      "automatic mode reports missing screen access")
var deniedUpgrade = existingInstall()
_ = deniedUpgrade.check(dock: .denied, screen: false, mode: .manual)
check(deniedUpgrade.check(dock: .denied, screen: false, mode: .manual).updateNotice == .dock,
      "manual mode reports actual Dock denial")

for mode in [ColorMode.automatic, .manual] {
    var healthy = existingInstall()
    _ = healthy.check(dock: .missing, screen: false, mode: mode)
    let success = healthy.check(dock: .ready, screen: mode.needsScreen, mode: mode)
    check(success.authorized && success.updateNotice == nil, "successful access retires the migration")
    var laterLaunch = PermissionMonitor(preferences: prefs, version: "1.5.3")
    _ = laterLaunch.check(dock: .missing, screen: false, mode: mode)
    let revoked = laterLaunch.check(dock: .missing, screen: false, mode: mode)
    check(revoked.warning == .dock && revoked.updateNotice == nil, "later revocation only warns in menu bar")
}
for version in ["1.5.2", "1.5.4", "1.5.30"] {
    var other = existingInstall(version: version)
    _ = other.check(dock: .missing, screen: false, mode: .automatic)
    let failure = other.check(dock: .missing, screen: false, mode: .automatic)
    check(failure.warning == .dock && failure.updateNotice == nil, "migration is exclusive to 1.5.3")
}
try migration.clear(prefs)

// Permission guidance must never ask for a grant the user already gave.
check(PermissionProgress().next == .dock, "start with Dock")
check(PermissionProgress(dock: .ready).next == .screen, "advance to screen capture")
check(PermissionProgress(screen: true).next == .dock, "keep existing screen grant")
check(PermissionProgress(dock: .ready, screen: true).next == nil, "skip onboarding when complete")
check(PermissionProgress(mode: .manual).next == .dock, "manual mode still requires Dock access")
check(PermissionProgress(dock: .ready, mode: .manual).next == nil, "no screen step for manual mode")
check(DockAccess.State.result(.apiDisabled, hasChildren: false) == .denied, "target denial overrides preflight")
check(DockAccess.State.result(.cannotComplete, hasChildren: false) == .waiting, "timeout is not denial")
check(DockAccess.State.result(.success, hasChildren: false) == .waiting, "wait for Dock children")
check(DockAccess.State.result(.success, hasChildren: true) == .ready, "actual Dock read succeeds")
for mode in [ColorMode.manual, .automatic] {
    for state in [DockAccess.State.denied, .checking, .waiting, .missing] {
        check(PermissionProgress(dock: state, screen: true, mode: mode).next == .dock, "gate screen on verified access")
    }
}
let guideSize = PermissionProgress.contentSize
for displayX in [-1440, 0, 1440] {
    let visible = CGRect(x: displayX, y: 72, width: 1440, height: 800)
    for x in [0, 300, 700] {
        let settings = CGRect(x: displayX + x, y: 120, width: 720, height: 688)
        let origin = PermissionProgress.origin(for: guideSize, beside: settings, within: visible)
        let guide = CGRect(origin: origin, size: guideSize)
        check(visible.contains(guide), "keep guide on Settings display")
        check(!settings.intersects(guide), "avoid Settings if a side is free")
    }
}
let small = CGRect(x: 0, y: 64, width: 1024, height: 640)
let narrow = PermissionProgress.origin(for: guideSize, beside: small, within: small)
check(narrow.x < 24 && small.contains(CGRect(origin: narrow, size: guideSize)), "prefer sidebar on small screens")
let unknown = PermissionProgress.origin(for: guideSize, beside: nil, within: small)
check(small.contains(CGRect(origin: unknown, size: guideSize)), "guide is visible without window metadata")

let menuImage = AppArtwork.menuIcon()
check(menuImage.isTemplate && menuImage.size == NSSize(width: 18, height: 18), "template menu icon")
check(menuImage.tiffRepresentation != nil, "menu icon renders")
let iconFile = NSImage(contentsOfFile: "Resources/AppIcon.icns")
let sizes = iconFile?.representations.filter { $0.pixelsWide == $0.pixelsHigh }.map(\.pixelsWide).sorted()
check(sizes == [16, 32, 32, 64, 128, 256, 256, 512, 512, 1024], "all standard and retina icon sizes")

var visibility = DockVisibility()
check(visibility.failure(.success, owner: 1, dock: 1, at: 1) == nil &&
      !visibility.needsProbe(at: 1.1) && visibility.needsProbe(at: 1.16), "only reuse a recent Dock hit")
visibility.invalidate()
check(visibility.needsProbe(at: 1.02), "discard a positive hit on a Space change")
for status: AXError in [.invalidUIElement, .cannotComplete, .success, .noValue] {
    guard case .unavailable? = visibility.failure(status, owner: nil, dock: 1, at: 2) else {
        fatalError("unverified owner treated as visible")
    }
    check(visibility.needsProbe(at: 2.01), "never cache a failed hit test")
}
guard case .hidden? = visibility.failure(.noValue, owner: nil, dock: 1, at: 2.02),
      case .hidden? = visibility.failure(.success, owner: 5, dock: 1, at: 2.04) else {
    fatalError("repeated misses or another owner must hide the indicators")
}
check(visibility.needsProbe(at: 2.05) && visibility.failure(.success, owner: 1, dock: 1, at: 2.05) == nil,
      "check for recovery immediately")
check(visibility.failure(.notImplemented, owner: nil, dock: 1, at: 3) == nil &&
      !visibility.needsProbe(at: 3.1), "avoid repeating unsupported hit tests on every frame")
check(visibility.failure(.success, owner: 1, dock: 1, at: 4, transition: true) == nil &&
      !visibility.needsProbe(at: 4.05) && visibility.needsProbe(at: 4.08),
      "recheck ownership sooner during a transition")
check(visibility.failure(.notImplemented, owner: nil, dock: 1, at: 5, transition: true) == nil &&
      !visibility.needsProbe(at: 5.1), "unsupported hit tests keep the normal cadence")
// Launch notification before the icon appears, followed by a layout shift.
// Both notifications share a deadline. Mouse movement has its own lifetime.
var motion = DockMotion()
check(!motion.tracking(at: 1), "timer stays idle without events")
motion.appEvent(at: 1)
check(motion.tracking(at: 1.2), "will-launch starts tracking without pointer movement")
motion.appEvent(at: 1.15)
check(motion.deadline == 2, "did-launch does not extend the hard cap")
check(!motion.needsDiscovery(at: 1.32), "coalesce delayed discoveries")
check(motion.needsDiscovery(at: 1.45) && !motion.needsDiscovery(at: 1.46), "one delayed rediscovery")
motion.moved(at: 1.45)
check(motion.tracking(at: 1.5) && !motion.tracking(at: 1.58), "stop once settled")
motion.appEvent(at: 1.85)
motion.moved(at: 1.98)
check(!motion.tracking(at: 2), "continuous layout changes stop at one second")
check(motion.needsDiscovery(at: 2.2), "delayed rediscovery survives frame timeout")
motion.pointerMoved(at: 2.1)
check(motion.tracking(at: 2.3) && !motion.tracking(at: 2.5), "pointer tail is bounded")
motion.finish()
check(!motion.tracking(at: 2.51), "link teardown")
motion.retry(at: 3)
check(motion.tracking(at: 3.05) && !motion.tracking(at: 3.21), "limited recovery for stale AX items")
motion.menuChanged(at: 4)
motion.pointerMoved(at: 4.01)
check(motion.tracking(at: 4.45) && !motion.tracking(at: 4.51), "track menu opening, then idle while open")
motion.finish()
motion.menuChanged(at: 12)
check(motion.tracking(at: 12) && !motion.tracking(at: 12.51), "closing a long-lived menu restarts tracking")
check(motion.deadline == 0 && !motion.needsDiscovery(at: 13), "menu activity does not simulate an app launch")
check(!motion.transitionSettled(at: 12.1) && motion.transitionSettled(at: 12.15), "only throttle a stationary menu after the initial frames")
motion.moved(at: 12.16)
check(!motion.transitionSettled(at: 12.2) && motion.transitionSettled(at: 12.27), "late movement restores full cadence")
motion.menuChanged(at: 12.28)
check(!motion.transitionSettled(at: 12.3), "rapid dismissal restores full cadence")
motion.pointerMoved(at: 12.31)
check(!motion.transitionSettled(at: 12.5), "keep tracking pointer sweeps during a menu transition")
motion.finish()
check(!motion.menuTransition(at: 12.51), "teardown cancels menu tracking")

motion.spaceChanged(at: 15)
check(motion.tracking(at: 15.05) && motion.transitionInterval(at: 15.05) == 0, "full cadence on Space change")
check(motion.transitionInterval(at: 15.3) > 0 && !motion.transitionSettled(at: 15.8) &&
      motion.transitionSettled(at: 15.87), "throttle reads before the wallpaper settles")
motion.moved(at: 15.7)
check(motion.transitionInterval(at: 15.72) == 0, "restore cadence when the Dock returns")
motion.spaceChanged(at: 15.75)
check(!motion.transitionSettled(at: 15.88) && motion.tracking(at: 16.4) &&
      !motion.tracking(at: 16.66), "last Space in a burst sets a bounded deadline")
check(!motion.needsDiscovery(at: 17) && motion.deadline == 0, "Space changes do not trigger app reflow")
motion.appEvent(at: 18)
motion.spaceChanged(at: 18.1)
check(motion.needsDiscovery(at: 18.3) && !motion.transitionSettled(at: 18.4), "preserve concurrent app launch")
motion.finish()
check(!motion.tracking(at: 18.5) && !motion.spaceTransition(at: 18.5), "cancel Space tracking on reset")
motion.spaceChanged(at: 20)
motion.spaceChanged(at: 20.15)
check(motion.transitionInterval(at: 20.16) > 0, "stationary swipes share a polling budget")
motion.dockMissing(at: 20.35)
motion.dockMissing(at: 21.1)
check(motion.tracking(at: 21.15) && !motion.tracking(at: 21.36), "late reveal watch has a fixed upper bound")
motion.spaceChanged(at: 23)
for i in 1...19 { motion.moved(at: 23 + Double(i) * 0.1) }
check(motion.tracking(at: 24.93) && motion.transitionInterval(at: 24.93) >= 0.08 &&
      !motion.transitionSettled(at: 24.93), "economical tracking through a long slide")
for i in 20...29 { motion.moved(at: 23 + Double(i) * 0.1) }
check(!motion.tracking(at: 26.01), "even endless movement has a hard cap")
motion.finish()
motion.moved(at: 26.02)
check(!motion.tracking(at: 26.05) && motion.needsSlideCheck(at: 26.05) &&
      !motion.needsSlideCheck(at: 26.13), "sparse slide checks stop when the icons do")
motion.moved(at: 28.01)
check(!motion.needsSlideCheck(at: 28.03), "sparse confirmation has a hard cap")

var returning = DockMotion()
returning.spaceChanged(at: 30)
returning.dockMissing(at: 30.1)
returning.finish()
check(returning.hiddenInterval(at: 31.21, policy: policy(true)) == 0, "late Dock uses the next ordinary tick")
returning.moved(at: 31.25)
check(returning.spaceTransition(at: 31.31) && !returning.tracking(at: 31.41), "last read can start a short slide")
returning.finish()
check(returning.hiddenInterval(at: 32.1, policy: policy()) == 1 &&
      returning.hiddenInterval(at: 93, policy: policy(true)) == 6, "back off only after a sustained hide")
returning.pointerMoved(at: 94)
check(returning.canThrottlePointer(at: 94.01), "distant cursor on a stationary row")
returning.moved(at: 94.04)
check(!returning.canThrottlePointer(at: 94.05), "restore full cadence when icons move")
returning.spaceChanged(at: 95)
returning.pointerMoved(at: 95.8)
check(!returning.canThrottlePointer(at: 95.87) && returning.transitionSettled(at: 95.87),
      "refresh stable colors even while the pointer keeps the display link running")

var edgeProbe = DockMotion()
_ = edgeProbe.hiddenInterval(at: 1, policy: policy())
edgeProbe.pointerMoved(at: 81, nearEdge: true)
check(edgeProbe.tracking(at: 81.4) && edgeProbe.transitionInterval(at: 81.4) == 0.08 &&
      edgeProbe.hiddenInterval(at: 81.4, policy: policy(true)) == 0,
      "a stationary pointer at the edge can reveal a long-hidden Dock")
check(!edgeProbe.tracking(at: 81.91) && edgeProbe.hiddenInterval(at: 81.91, policy: policy(true)) == 6,
      "bound the extra checks and restore idle backoff")
edgeProbe.pointerMoved(at: 82, nearEdge: true)
edgeProbe.leftEdge(at: 82.1)
check(!edgeProbe.tracking(at: 82.4), "a pointer leaving the edge cancels the probes")
edgeProbe.pointerMoved(at: 83, nearEdge: true)
edgeProbe.moved(at: 83.42)
check(!edgeProbe.tracking(at: 83.43) && edgeProbe.transitionInterval(at: 83.43) == 0,
      "ordinary reveal tracking takes over on the first visible frame")
edgeProbe.leftEdge(at: 83.45)
check(edgeProbe.tracking(at: 83.9) && edgeProbe.transitionInterval(at: 83.9) == 0.08 &&
      !edgeProbe.tracking(at: 84.1), "watch briefly for a delayed hide after the pointer leaves")
_ = edgeProbe.hiddenInterval(at: 83.95, policy: policy())
check(!edgeProbe.tracking(at: 83.96), "a confirmed hide ends the exit probes")
edgeProbe.finish()
check(!edgeProbe.tracking(at: 84.2), "no leftover edge probes after teardown")

var autoHide = DockMotion()
autoHide.followReveal(at: 10, partial: false)
autoHide.moved(at: 10)
check(autoHide.tracking(at: 10.12) && !autoHide.tracking(at: 10.15), "short check for a stationary reveal")
autoHide.followReveal(at: 11, partial: true)
autoHide.moved(at: 11)
check(!autoHide.movingAfterReveal(at: 11.01), "first visible row can be sampled")
autoHide.moved(at: 11.2)
check(autoHide.movingAfterReveal(at: 11.22) && !autoHide.movingAfterReveal(at: 11.25),
      "retry contrast once the returning row stops")
for i in 3...9 { autoHide.moved(at: 11 + Double(i) * 0.1) }
check(autoHide.tracking(at: 11.94) && !autoHide.tracking(at: 11.96), "movement cannot extend auto-hide indefinitely")

for side in [Edge.bottom, .left, .right] {
    let icons = normal.icons.map { icon -> CGRect in
        let p = side.center(of: icon, on: screen, inset: 26)
        let along = side == .bottom ? p.x : screen.minY + (icon.midX - screen.minX)
        return CGRect(x: (side == .bottom ? along : p.x) - 24, y: (side == .bottom ? p.y : along) - 24,
                      width: 48, height: 48)
    }
    let base = DockRow(screen: screen, edge: side, icons: icons)
    func shifted(_ distance: CGFloat, _ bounce: CGFloat) -> DockRow {
        let x = side == .bottom ? distance : bounce
        let y = side == .bottom ? bounce : distance
        return DockRow(screen: screen, edge: side, icons: base.icons.map { $0.offsetBy(dx: x, dy: y) })
    }
    check(!shifted(0.2, 20).moved(from: base), "ignore bounce and noise on \(side)")
    check(shifted(0.5, 0).moved(from: base), "half-point motion on \(side)")
    check(shifted(-22, 0).moved(from: base), "existing apps shift on \(side)")
    check(shifted(3, 0).canReuseRevealSample(from: base), "short slide reuses only initial colors on \(side)")
    check(shifted(9, 0).canReuseRevealSample(from: base), "consistent motion within the same icon on \(side)")
    let reflow = DockRow(screen: screen, edge: side, icons: [shifted(9, 0).icons[0], base.icons[1]])
    check(!reflow.canReuseRevealSample(from: base), "do not treat one moving icon as a slide on \(side)")
    check(!shifted(14, 0).canReuseRevealSample(from: base) && !shifted(0, 2).canReuseRevealSample(from: base),
          "reject distant colors or a changed Dock inset on \(side)")

    let outward: CGFloat = side == .left ? -1 : 1
    let away = shifted(0, 4 * outward)
    var hiding = DockAlignment()
    _ = hiding.update(base, switchingSpaces: false, at: 1)
    let split = DockRow(screen: screen, edge: side, icons: [base.icons[0], away.icons[1]])
    check(!hiding.update(split, switchingSpaces: false, at: 1.01),
          "one icon cannot start auto-hide on \(side)")
    check(hiding.update(shifted(0, 2 * outward), switchingSpaces: false, at: 1.02) && hiding.retreat == 2,
          "follow the row even before the first Space notification on \(side)")
    check(hiding.update(away, switchingSpaces: false, at: 1.04) && hiding.retreat == 4,
          "keep the original rest position through auto-hide on \(side)")
    check(!hiding.update(away, switchingSpaces: true, at: 3) && hiding.retreat == 4 &&
          hiding.update(base, switchingSpaces: true, at: 3.03) && hiding.retreat == 0,
          "a hidden row cannot change the native-dot baseline on \(side)")
    _ = hiding.update(away, switchingSpaces: false, at: 4)
    check(hiding.update(away, switchingSpaces: false, at: 4.2) && hiding.retreat == 0 &&
          !hiding.update(away, switchingSpaces: true, at: 5),
          "accept a lasting Dock layout change on \(side)")
    var alignment = DockAlignment()
    check(!alignment.update(base, switchingSpaces: false), "learn rest position on \(side)")
    let bounce = DockRow(screen: screen, edge: side, icons: [base.icons[0], away.icons[1]])
    check(!alignment.update(bounce, switchingSpaces: true), "ignore one bouncing icon on \(side)")
    check(alignment.update(away, switchingSpaces: true) && alignment.retreat == 4, "follow Dock on \(side)")
    let exception = DockRow(screen: screen, edge: side, icons: away.icons + [shifted(0, -8 * outward).icons[0]])
    check(!alignment.update(exception, switchingSpaces: true) && alignment.retreat == 4,
          "one bouncing icon must not move the entire sliding row on \(side)")
    check(!alignment.update(away, switchingSpaces: true), "no cumulative drift on \(side)")
    check(alignment.update(shifted(10, outward), switchingSpaces: true) && alignment.retreat == 1,
          "follow the returning row on both axes on \(side)")
    check(alignment.update(base, switchingSpaces: true) && alignment.retreat == 0, "settle on \(side)")
    let foreign = DockRow(screen: screen.offsetBy(dx: 5, dy: 5), edge: side, icons: away.icons)
    check(!alignment.update(foreign, switchingSpaces: true), "never reuse the old screen's alignment")
    check(!foreign.canReuseRevealSample(from: away), "reject first colors from another screen")
    var calibration = DockAlignment()
    _ = calibration.update(away, switchingSpaces: true, calibrate: true, at: 1)
    _ = calibration.update(base, switchingSpaces: true, at: 1.03)
    _ = calibration.update(base, switchingSpaces: true, at: 1.06)
    check(calibration.calibrating && !calibration.knows(base), "wait for a stable inset on \(side)")
    _ = calibration.update(base, switchingSpaces: true, at: 1.08)
    check(!calibration.calibrating && calibration.knows(base) &&
          calibration.update(away, switchingSpaces: true, at: 1.1) && calibration.retreat == 4,
          "new display learns the final inset on \(side)")
    _ = calibration.update(away, switchingSpaces: true, calibrate: true, at: 2)
    for i in 1...48 {
        _ = calibration.update(i % 2 == 0 ? away : base, switchingSpaces: true, at: 2 + Double(i) * 0.02)
        if i == 20 { check(calibration.calibrating, "don't sample a continuing 400ms reveal on \(side)") }
    }
    check(!calibration.calibrating, "bound an unstable first inset on \(side)")
}

let editor = Focus(path: "/Example/Editor.app", bundleID: "test.editor")
let expanded = [finder, editor, browser]
let indices = Focus.previousIndices(from: running, to: expanded)
check(indices == [0,nil,1], "new icon in the middle keeps neighbors")
let remapped = colors.remapped(indices)
check(remapped.iconInks == [.white, nil, .black] && remapped.ink(at: 1, perIcon: true) == colors.ink,
      "new icon uses shared fallback")
check(colors.remapped([1,0]).iconInks == [.black,.white], "reordered colors follow identity")
check(remapped.ink == colors.ink && remapped.patches[0] === colors.patches[0] &&
      remapped.patches[1] == nil && remapped.patches[2] === colors.patches[1], "reuse only known patches")
check(Focus.previousIndices(from: expanded, to: running) == [0,2], "reuse on quit")
check(Focus.previousIndices(from: running, to: [browser,finder]) == [1,0], "same count reorder")
check(Focus.previousIndices(from: running, to: [browser,browser]) == [1,nil], "never share a dot layer")
check(Focus.previousIndices(from: [browser,browser], to: [browser]) == [nil], "ambiguous originals")
check(Focus.previousIndices(from: running, to: [Focus(path: nil,bundleID: "test.web")]) == [1], "stable identity fallback")
check(disabled.remapped(indices).patches.allSatisfy { $0 == nil }, "respect disabled system dots")

func policy(_ low: Bool = false, _ thermal: ProcessInfo.ThermalState = .nominal,
            gb: UInt64 = 16, cores: Int = 8, slow: Bool = false) -> TrackingPolicy {
    TrackingPolicy(lowPower: low, thermal: thermal, memory: gb << 30, cores: cores, slowReads: slow)
}
check(policy().fps == 60 && policy().sampleInterval == 3, "standard display and sample limits")
for limited in [policy(true), policy(false,.serious), policy(false,.critical),
                policy(gb: 8), policy(cores: 6), policy(slow: true)] {
    check(limited.fps == 30 && limited.sampleInterval == 5 && limited.idleInterval > policy().idleInterval,
          "save power on thermal, power, hardware or latency constraints")
}
var idle = DockMotion()
idle.moved(at: 10)
check(idle.idleInterval(at: 24, policy: policy()) == 1 && idle.idleInterval(at: 25, policy: policy()) == 2 &&
      idle.idleInterval(at: 70, policy: policy()) == 4 && idle.idleInterval(at: 70, policy: policy(true)) == 6,
      "bounded idle backoff")
idle.appEvent(at: 71)
check(idle.idleInterval(at: 71, policy: policy()) == 1, "event ends idle backoff")
var cadence = SampleSchedule()
check(cadence.ready(at: 0, policy: policy()), "first capture immediate")
cadence.started(at: 0)
cadence.invalidateBrightness()
check(!cadence.ready(at: 0.5, policy: policy()), "movement respects minimum capture delay")
var reveal = cadence
check(!reveal.ready(at: 0.1, policy: policy(), revealing: true) &&
      reveal.ready(at: 0.13, policy: policy(), revealing: true), "retry missing first appearance")
reveal.started(at: 0.13)
check(!reveal.ready(at: 0.5, policy: policy(), revealing: true), "never retry continuously during a swipe")
var stopped = reveal
check(!stopped.ready(at: 0.2, policy: policy(), revealing: true, settled: true) &&
      stopped.ready(at: 0.26, policy: policy(), revealing: true, settled: true), "allow a single settled capture")
stopped.started(at: 0.26)
check(!stopped.ready(at: 0.51, policy: policy(), revealing: true, settled: true), "retry budget does not renew itself")
reveal.failed(at: 0.54)
check(!reveal.ready(at: 1.5, policy: policy(), revealing: true), "reveal respects capture failure backoff")
for _ in 0...6 { cadence.succeeded([0.1, 0.5]) }
check(!cadence.ready(at: 11, policy: policy()) && cadence.ready(at: 12, policy: policy()), "stable sample interval")
check(!cadence.ready(at: 19, policy: policy(true)) && cadence.ready(at: 20, policy: policy(true)), "low power interval")
var wallpaper = cadence
wallpaper.wallpaperChanged(at: 1)
check(wallpaper.ready(at: 1, policy: policy(true)), "wallpaper interrupts stable low power interval")
wallpaper.started(at: 1)
wallpaper.wallpaperChanged(at: 1.1)
check(!wallpaper.succeeded([0.1, 0.5]), "discard capture started before wallpaper change")
check(!wallpaper.ready(at: 1.5, policy: policy()), "repeated writes respect capture minimum")
wallpaper.started(at: 1.7)
check(wallpaper.succeeded([0.3, 0.6]), "accept transitional colors")
check(wallpaper.ready(at: 2.4, policy: policy()), "sample again after transition")
wallpaper.started(at: 2.4)
wallpaper.succeeded([0.8, 0.9])
check(!wallpaper.ready(at: 14, policy: policy()) && wallpaper.ready(at: 14.5, policy: policy()) &&
      !wallpaper.ready(at: 22, policy: policy(true)) && wallpaper.ready(at: 22.5, policy: policy(true)),
      "resume previous stable intervals after wallpaper change")
wallpaper.failed(at: 23)
wallpaper.wallpaperChanged(at: 23.1)
check(!wallpaper.ready(at: 23.9, policy: policy()) && wallpaper.ready(at: 24, policy: policy()),
      "wallpaper respects capture failure backoff")
cadence.succeeded([0.5, 0.1])
check(cadence.ready(at: 3, policy: policy()), "unchanged median does not hide local change")
for retry in [1,2,4,8,16,30,30] {
    cadence.failed(at: 100)
    cadence.invalidateBrightness()
    let due = Double(100 + retry)
    check(!cadence.ready(at: due - 0.1, policy: policy()) && cadence.ready(at: due, policy: policy()),
          "failure backoff survives motion")
}
cadence.succeeded([0.2])
cadence.failed(at: 150)
check(cadence.ready(at: 151, policy: policy()), "success resets backoff")
var budget = ReadBudget()
budget.record(seconds: 0.02, at: 1)
budget.record(seconds: 0.02, at: 1.02)
check(!budget.reduced(at: 1.03), "isolated slow reads do not throttle")
budget.record(seconds: 0.02, at: 1.04)
check(budget.reduced(at: 3.9) && !budget.reduced(at: 4.05), "recover after slow reads")

// A pointer sweep can move different icons in opposite directions. Forecast
// each from measured geometry, including vertical Docks on a secondary display.
for edge in [Edge.bottom, .left, .right] {
    let origin = edge.center(of: CGRect(x: -820, y: 160, width: 40, height: 40), on: screen, inset: 24)
    func point(_ x: CGFloat) -> CGPoint { edge.offset(origin, along: x, inward: 0) }
    func icon(_ x: CGFloat) -> CGRect {
        let p = point(x)
        return CGRect(x: p.x - 24, y: p.y - 24, width: 48, height: 48)
    }
    let row = DockRow(screen: screen, edge: edge, icons: [icon(0), icon(60), icon(300), icon(-60)])
    let next = DockRow(screen: screen, edge: edge, icons: [icon(-4), icon(8 + 60), icon(304), icon(-92)])
    var predictor = DockPredictor()
    func observe(_ x: CGFloat, _ t: Double, lead: Double = 0.016) -> DockProjection? {
        predictor.observe(cursor: point(x), at: t, lead: lead, previous: row, current: next)
    }
    check(observe(0, 0) == nil && observe(16, 0.016) == nil, "need consistent pointer direction")
    let projection = observe(32, 0.032)!
    check(abs(projection.offset(for: next.icons[0], at: 0) + 4) < 0.001, "per-icon velocity on \(edge)")
    check(projection.offset(for: next.icons[1], at: 1) == 5, "cap lead distance")
    check(projection.offset(for: next.icons[2], at: 2) == 0, "ignore distant icon")
    check(projection.offset(for: next.icons[3], at: 3) == 0, "ignore layout jump")
    check(projection.offset(for: row.icons[0], at: 0) == 0, "no drift for stationary icon")
    check(observe(16, 0.048) == nil, "reverse cancels lead")
    let reverse = observe(0, 0.064, lead: 0.008)!
    check(abs(reverse.offset(for: next.icons[0], at: 0) + 2) < 0.001, "shorter presentation interval")
    check(observe(0, 0.080) == nil, "stop cancels lead")
    check(observe(1, 0.096) == nil && observe(2, 0.112) == nil, "slow movement stays measured")
    check(observe(18, 0.128, lead: -1) == nil, "missed frame")
    check(observe(34, 0.25) == nil, "stale measurements")
    check(observe(50, 0.266) == nil, "do not reuse stale speed")
    check(predictor.observe(cursor: point(66), at: 0.282, lead: 0.016, previous: row,
                            current: DockRow(screen: screen, edge: edge, icons: [icon(0)])) == nil,
          "no projection across membership changes")
}

// Compare next-frame position errors using a deterministic, synthetic zoom.
func sweepError(lead: Double) -> (measured: Double, predicted: Double) {
    let dt = 1.0 / 60
    let display = CGRect(x: 0, y: 0, width: 1440, height: 900)
    func cursor(_ t: Double) -> CGPoint { CGPoint(x: 720 + 400 * sin(2 * .pi * t), y: 876) }
    func geometry(_ t: Double) -> DockRow {
        let pointer = cursor(t).x
        let icons = (0..<20).map { i -> CGRect in
            let x = CGFloat(274 + 48 * i)
            let d = x - pointer
            let w = exp(-d * d / (2 * 84 * 84))
            let side = 48 + 24 * w
            return CGRect(x: x + 0.5 * d * w - side / 2, y: 898 - side, width: side, height: side)
        }
        return DockRow(screen: display, edge: .bottom, icons: icons)
    }
    var predictor = DockPredictor()
    var previous: DockRow?
    var raw = 0.0, projected = 0.0
    for frame in 0..<120 {
        let t = Double(frame) * dt
        let row = geometry(t), target = geometry(t + lead)
        let forecast = predictor.observe(cursor: cursor(t), at: t, lead: lead, previous: previous, current: row)
        for (i, icon) in row.icons.enumerated() {
            let delta = target.icons[i].midX - icon.midX
            raw += abs(delta)
            projected += abs(delta - (forecast?.offset(for: icon, at: i) ?? 0))
        }
        previous = row
    }
    return (raw / 2400, projected / 2400)
}
for lead in [1.0 / 60, 1.0 / 120] {
    let error = sweepError(lead: lead)
    check(error.predicted < error.measured * 0.8, "reduce synthetic sweep error by at least 20%")
    print(String(format: "Synthetic sweep, %.2f ms ahead, MAE %.3f -> %.3f pt",
                 lead * 1000, error.measured, error.predicted))
}

print("Passed \(count) checks")
