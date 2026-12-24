import CoreGraphics
import Foundation

// Global Quartz coordinates, with the origin at the upper left of the primary display.
enum Edge: String {
    case bottom, left, right

    func center(of icon: CGRect, on screen: CGRect, inset: CGFloat) -> CGPoint {
        switch self {
        case .bottom: return CGPoint(x: icon.midX, y: screen.maxY - inset)
        case .left:   return CGPoint(x: screen.minX + inset, y: icon.midY)
        case .right:  return CGPoint(x: screen.maxX - inset, y: icon.midY)
        }
    }

    func strip(on screen: CGRect, icons: [CGRect]) -> CGRect {
        let row = icons.reduce(CGRect.null) { $0.union($1) }
        let depth: CGFloat = 22
        switch self {
        case .bottom: return CGRect(x: row.minX, y: screen.maxY - depth, width: row.width, height: depth)
        case .left: return CGRect(x: screen.minX, y: row.minY, width: depth, height: row.height)
        case .right: return CGRect(x: screen.maxX - depth, y: row.minY, width: depth, height: row.height)
        }
    }

    func offset(_ p: CGPoint, along: CGFloat, inward: CGFloat) -> CGPoint {
        switch self {
        case .bottom: return CGPoint(x: p.x + along, y: p.y - inward)
        case .left: return CGPoint(x: p.x + inward, y: p.y + along)
        case .right: return CGPoint(x: p.x - inward, y: p.y + along)
        }
    }
}

struct DockRow: Equatable {
    let screen: CGRect
    let edge: Edge
    let icons: [CGRect]

    // Keep the overlay window fixed during magnification. Only individual layers move.
    var canvas: CGRect { edge.strip(on: screen, icons: [screen]) }

    var strip: CGRect { edge.strip(on: screen, icons: icons).integral.intersection(screen) }

    func centers(inset: CGFloat) -> [CGPoint] {
        icons.map { edge.center(of: $0, on: screen, inset: inset) }
    }

    func panelFrame(primaryHeight: CGFloat) -> CGRect {
        CGRect(x: canvas.minX, y: primaryHeight - canvas.maxY, width: canvas.width, height: canvas.height)
    }

    func local(_ p: CGPoint) -> CGPoint {
        let bounds = canvas
        return CGPoint(x: p.x - bounds.minX, y: bounds.maxY - p.y)
    }
}

enum Ink: Equatable {
    case black, white

    static func contrasting(_ luminance: Double, previous: Ink? = nil) -> Ink {
        // The contrast ratios against white and black cross at L = sqrt(.0525) - .05.
        if (0.17...0.19).contains(luminance), let previous { return previous }
        return luminance < 0.17913 ? .white : .black
    }
}

struct Samples {
    private let pixels: [UInt8]
    private let width: Int
    private let height: Int
    private let rect: CGRect
    private static let linear = (0...255).map { value -> Double in
        let s = Double(value) / 255
        return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
    }

    init?(image: CGImage, rect: CGRect) {
        guard !rect.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ok = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        self.rect = rect
        width = w
        height = h
        pixels = data
    }

    private func index(_ point: CGPoint) -> Int {
        let x = min(width - 1, max(0, Int((point.x - rect.minX) * CGFloat(width) / rect.width)))
        let y = min(height - 1, max(0, Int((point.y - rect.minY) * CGFloat(height) / rect.height)))
        return 4 * (y * width + x)
    }

    func light(_ point: CGPoint) -> Double {
        let i = index(point)
        let lookup = Self.linear
        return 0.2126 * lookup[Int(pixels[i])] + 0.7152 * lookup[Int(pixels[i+1])] + 0.0722 * lookup[Int(pixels[i+2])]
    }

    func sample(at center: CGPoint, edge: Edge) -> (light: Double, rgb: RGB) {
        // Median by luminance rejects the system dot, borders and stray moving dots.
        var values = [(Double, Int)]()
        for along: CGFloat in [-8, -7, -6, -5, 5, 6, 7, 8] {
            for inward: CGFloat in [-1, 0, 1] {
                let point = edge.offset(center, along: along, inward: inward)
                values.append((light(point), index(point)))
            }
        }
        values.sort { $0.0 < $1.0 }
        let a = values[11], b = values[12]
        func channel(_ n: Int) -> Double {
            (Double(pixels[a.1 + n]) + Double(pixels[b.1 + n])) / 510
        }
        return ((a.0 + b.0) / 2, RGB(red: channel(0), green: channel(1), blue: channel(2)))
    }

    func palette(row: DockRow, native: CGFloat, inset: CGFloat, previous: [Palette]) -> [Palette] {
        row.icons.enumerated().map { i, icon in
            let target = row.edge.center(of: icon, on: row.screen, inset: inset)
            let original = row.edge.center(of: icon, on: row.screen, inset: native)
            let color = sample(at: target, edge: row.edge)
            let prior = previous.count == row.icons.count ? previous[i].ink : nil
            let bg = inset == native ? color.rgb : sample(at: original, edge: row.edge).rgb
            return Palette(ink: .contrasting(color.light, previous: prior), background: color.rgb, nativeBackground: bg)
        }
    }

    // Only run while the panel is hidden. Look for a small round mark common to the icons.
    func nativeInset(for row: DockRow) -> CGFloat? {
        var best: CGFloat?
        var bestScore = 0.032
        let edge = row.edge
        for step in 7...32 {
            let inset = CGFloat(step) / 2
            var scores = [Double]()
            for p in row.centers(inset: inset) {
                func sample(_ along: CGFloat, _ inward: CGFloat) -> Double {
                    light(edge.offset(p, along: along, inward: inward))
                }
                let sides = (sample(-4, 0) + sample(4, 0)) / 2
                let core = (sample(0, 0) * 2 + sample(1, 0) + sample(-1, 0) + sample(0, 1) + sample(0, -1)) / 6
                let noise = abs(sample(-4, 0) - sample(4, 0)) +
                    abs(sample(0, -3) - sides) + abs(sample(0, 3) - sides)
                scores.append(abs(core - sides) - 0.55 * noise)
            }
            guard !scores.isEmpty else { continue }
            scores.sort()
            let score = scores[(scores.count - 1) / 2]
            if score > bestScore {
                bestScore = score
                best = inset
            }
        }
        return best
    }
}
