import CoreGraphics
import Foundation

// Global Quartz coordinates, with the origin at the upper left of the primary display.
enum Edge: String {
    case bottom, left, right
    static let stripDepth: CGFloat = 22

    func gap(from icon: CGRect, on screen: CGRect) -> CGFloat {
        switch self {
        case .bottom: return screen.maxY - icon.maxY
        case .left: return icon.minX - screen.minX
        case .right: return screen.maxX - icon.maxX
        }
    }

    func center(of icon: CGRect, on screen: CGRect, inset: CGFloat) -> CGPoint {
        switch self {
        case .bottom: return CGPoint(x: icon.midX, y: screen.maxY - inset)
        case .left:   return CGPoint(x: screen.minX + inset, y: icon.midY)
        case .right:  return CGPoint(x: screen.maxX - inset, y: icon.midY)
        }
    }

    func strip(on screen: CGRect, icons: [CGRect]) -> CGRect {
        let row = icons.reduce(CGRect.null) { $0.union($1) }
        let depth = Self.stripDepth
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

struct Appearance {
    static let patchSize: CGFloat = 10
    let ink: Ink
    let iconInks: [Ink?]
    let patches: [CGImage?]

    func ink(at index: Int, perIcon: Bool) -> Ink {
        perIcon ? iconInks[index] ?? ink : ink
    }

    static func manual(count: Int) -> Appearance {
        Appearance(ink: .white, iconInks: Array(repeating: nil, count: count),
                   patches: Array(repeating: nil, count: count))
    }
}

struct Samples {
    private let pixels: [UInt8]
    private let width: Int
    private let height: Int
    private let rect: CGRect
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    private static let linear = (0...255).map { value -> Double in
        let s = Double(value) / 255
        return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
    }

    init?(image: CGImage, rect: CGRect) {
        guard !rect.isEmpty, let space = Self.colorSpace else { return nil }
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

    // Sample beyond the longest bar and its antialiased border, even on 1x displays.
    private static let clearance: CGFloat = DotOptions.barLengths.upperBound / 2 + 2

    func sample(at center: CGPoint, edge: Edge) -> Double {
        let d = Self.clearance
        var values = [Double]()
        values.reserveCapacity(18)
        let offsets: [CGFloat] = [-d - 2, -d - 1, -d, d, d + 1, d + 2]
        for along in offsets {
            for inward: CGFloat in [-1, 0, 1] {
                values.append(light(edge.offset(center, along: along, inward: inward)))
            }
        }
        values.sort()
        return (values[8] + values[9]) / 2
    }

    func brightness(row: DockRow, inset: CGFloat) -> [Double] {
        row.centers(inset: inset).map { sample(at: $0, edge: row.edge) }
    }

    func appearance(row: DockRow, native: CGFloat, brightness: [Double],
                    previous: Appearance?, coverNative: Bool) -> Appearance {
        let sorted = brightness.sorted()
        let n = sorted.count
        let median = n > 0 ? (sorted[(n-1)/2] + sorted[n/2]) / 2 : 0
        let ink = Ink.contrasting(median, previous: previous?.ink)
        let previousInks = previous?.iconInks ?? []
        let iconInks = brightness.enumerated().map { i, value in
            Ink.contrasting(value, previous: previousInks.indices.contains(i) ? previousInks[i] : nil)
        }
        let patches = row.centers(inset: native).map {
            coverNative ? patch(at: $0, edge: row.edge) : nil
        }
        return Appearance(ink: ink, iconInks: iconInks, patches: patches)
    }

    // Reconstruct each scanline across the original indicator from two points
    // on the same line. This preserves the highlight at the edge of the Dock.
    func patch(at center: CGPoint, edge: Edge) -> CGImage? {
        let scale = max(1, (CGFloat(width) / rect.width).rounded())
        let side = Int(Appearance.patchSize * scale)
        let half = Appearance.patchSize / 2
        let horizontal = edge == .bottom
        let d = Self.clearance
        var rgba = [UInt8](repeating: 0, count: side * side * 4)
        for line in 0..<side {
            let across = (CGFloat(line) + 0.5) / scale - half
            let inward = edge == .left ? across : -across
            let a = index(edge.offset(center, along: -d, inward: inward))
            let b = index(edge.offset(center, along: d, inward: inward))
            for sample in 0..<side {
                let along = (CGFloat(sample) + 0.5) / scale - half
                let alpha = min(1, max(0, half - hypot(along, across)))
                guard alpha > 0 else { continue }
                let t = (along + d) / (2 * d)
                let dst = 4 * (horizontal ? line * side + sample : sample * side + line)
                for c in 0..<3 {
                    let color = CGFloat(pixels[a+c]) * (1-t) + CGFloat(pixels[b+c]) * t
                    rgba[dst+c] = UInt8((color * alpha).rounded())
                }
                rgba[dst+3] = UInt8((255 * alpha).rounded())
            }
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let space = Self.colorSpace else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: side * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    // Only run while the panel is hidden. Look for a small round mark common to the icons.
    func nativeInset(for row: DockRow) -> CGFloat? {
        guard !row.icons.isEmpty else { return nil }
        var best: CGFloat?
        var bestScore = 0.032
        let edge = row.edge
        var scores = [Double]()
        scores.reserveCapacity(row.icons.count)
        for step in 7...32 {
            let inset = CGFloat(step) / 2
            scores.removeAll(keepingCapacity: true)
            for icon in row.icons {
                let p = edge.center(of: icon, on: row.screen, inset: inset)
                func sample(_ along: CGFloat, _ inward: CGFloat) -> Double {
                    light(edge.offset(p, along: along, inward: inward))
                }
                let left = sample(-4, 0), right = sample(4, 0)
                let sides = (left + right) / 2
                let core = (sample(0, 0) * 2 + sample(1, 0) + sample(-1, 0) + sample(0, 1) + sample(0, -1)) / 6
                let noise = abs(left - right) +
                    abs(sample(0, -3) - sides) + abs(sample(0, 3) - sides)
                scores.append(abs(core - sides) - 0.55 * noise)
            }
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
