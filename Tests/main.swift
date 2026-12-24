import Foundation
import CoreGraphics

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
                let light = overlay.sample(at: p, edge: edge).light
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
check(options.strength(for: finder, front: finder) == 0.85, "front app full")
check(options.strength(for: browser, front: finder) == 0.425, "background half")
check(options.strength(for: browser, front: browser) == 0.85, "focus changed")
check(options.strength(for: finder, front: nil) == 0.85, "unknown foreground")
check(finder.matches(Focus(path: nil, bundleID: "com.apple.finder")), "bundle fallback")
check(browser.matches(Focus(path: browser.path, bundleID: nil)), "path fallback")
check(!browser.matches(finder), "different app")
options.dimBackground = false
check(options.strength(for: browser, front: finder) == 0.85, "equal when disabled")
check(options.inset(from: 8) == 9.5, "half-point position")
options.offset = -12
check(options.inset(from: 8) == 3.5, "outer edge limit")
options.offset = 12
check(options.inset(from: 8) == 18.5, "inner edge limit")
let blue = RGB(red: 0, green: 0.25, blue: 0.5)
check(blue.mixed(with: .white, strength: 0) == blue, "zero blends into Dock")
check(blue.mixed(with: .black, strength: 1) == .black, "max black")
check(blue.mixed(with: .white, strength: 1) == .white, "max white")
check(blue.mixed(with: .white, strength: 0.5) == RGB(red: 0.5, green: 0.625, blue: 0.75), "channel blend")
let normal = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -900, y: 610, width: 48, height: 48), CGRect(x: -840, y: 610, width: 48, height: 48)])
let enlarged = DockRow(screen: screen, edge: .bottom, icons: [
    CGRect(x: -920, y: 586, width: 72, height: 72), CGRect(x: -838, y: 610, width: 48, height: 48)])
check(normal.panelFrame(primaryHeight: 900) == enlarged.panelFrame(primaryHeight: 900), "fixed overlay on zoom")
check(normal.strip != enlarged.strip, "only capture varies")
let samples = render(normal, scale: 2, radius: 2, depth: 8)
let colors = samples.palette(row: normal, native: 8, inset: 14.5, previous: [])
check(colors[0].ink == .white && colors[1].ink == .black, "mixed Dock ink after reposition")
check(colors[0].nativeBackground.red < 0.1 && colors[1].nativeBackground.red > 0.9, "sample masks")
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
print("Passed \(count) checks")
