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
            let inset = samples.nativeInset(for: row) ?? -100
            check(abs(inset - depth) <= 1, "automatic position \(edge) \(scale) \(depth) -> \(inset)")
            let overlay = render(row, scale: scale, radius: 3.5, depth: depth)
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
        check(front.gray == back.gray && front.size != back.size, "distinguish even with dimming off")
        check((edge == .bottom ? front.size.width : front.size.height) > diameter, "bar direction")
    }
    check(options.insetRange.lowerBound > diameter/2 && options.insetRange.upperBound < 22-diameter/2, "no clipping")
}
options.diameter = 7.5
let normal = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -900, y: 610, width: 48, height: 48), CGRect(x: -840, y: 610, width: 48, height: 48)])
let enlarged = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -920, y: 586, width: 72, height: 72), CGRect(x: -838, y: 610, width: 48, height: 48)])
check(normal.panelFrame(primaryHeight: 900) == enlarged.panelFrame(primaryHeight: 900), "fixed overlay on zoom")
check(normal.strip != enlarged.strip, "only capture varies")
let samples = render(normal, scale: 2, radius: 2, depth: 8)
let colors = samples.appearance(row: normal, native: 8, inset: 14.5, previous: nil, coverNative: true)
check(colors.ink == .black && colors.patches.count == 2, "one ink for opposite backgrounds")
let disabled = samples.appearance(row: normal, native: 8, inset: 14.5, previous: nil, coverNative: false)
check(disabled.patches.allSatisfy { $0 == nil }, "no mask when native indicators are disabled")
for ink in [Ink.black, .white] {
    let defaults = DotOptions()
    let active = Mark(active: true, edge: .bottom, ink: ink, options: defaults)
    let background = Mark(active: false, edge: .bottom, ink: ink, options: defaults)
    check(active.gray == (ink == .white ? 1 : 0), "solid active mark")
    check(background.gray != active.gray && background.opacity == 1, "uniform background shade")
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
                let gray = distance < 2.8 ? UInt8(0) : reference(x, y)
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
let custom = DotOptions(contrast: 76, diameter: 8.5, offset: -2.5, dimBackground: false)
try migration.prepare(custom)
let savedData = try Data(contentsOf: migration.url)
let keys = try JSONSerialization.jsonObject(with: savedData) as! [String: Any]
check(Set(keys.keys) == Set(["contrast", "diameter", "offset", "dimBackground"]), "display preferences only")
try migration.restoreIfNeeded(prefs)
check(DotOptions.load(from: prefs) == custom, "fill all missing display preferences")
check(!FileManager.default.fileExists(atPath: migration.url.path), "one time migration")
try migration.prepare(custom)
prefs.set(0, forKey: "dotContrast")
prefs.removeObject(forKey: "dotOffset")
try migration.restoreIfNeeded(prefs)
check(DotOptions.load(from: prefs).contrast == 0 && DotOptions.load(from: prefs).offset == -2.5, "preserve explicit zero")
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
prefs.set("untouched", forKey: "unrelated")
loginState = .enabled
try migration.prepareRemoval(login: login, preferences: prefs)
check(loginState == .notRegistered && removals == 2, "uninstall cancels login")
check(DotOptions.load(from: prefs) == DotOptions(), "reset defaults")
check(prefs.string(forKey: "unrelated") == "untouched", "limit removal to owned preferences")
check(!FileManager.default.fileExists(atPath: migration.url.path), "remove backup too")
check(PrivacyRepair.dock.arguments == ["reset", "Accessibility", "local.macdockdots.app"], "AX limited to this application")
check(PrivacyRepair.screen.arguments == ["reset", "ScreenCapture", "local.macdockdots.app"], "screen limited to this application")

// Permission guidance must never ask for a grant the user already gave.
check(PermissionProgress().next == .dock, "start with Dock")
check(PermissionProgress(dock: true).next == .screen, "advance to screen capture")
check(PermissionProgress(screen: true).next == .dock, "keep existing screen grant")
check(PermissionProgress(dock: true, screen: true).next == nil, "skip onboarding when complete")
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
print("Passed \(count) checks")
