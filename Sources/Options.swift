import AppKit

enum ColorMode: String, Codable {
    case automatic, manual

    var needsScreen: Bool { self == .automatic }
}

enum ActiveColorSource: String, Codable {
    case automatic, custom, accent
}

enum IndicatorStyle: String, CaseIterable, Codable {
    case standard, classic, minimal, neon, ring, diamond

    var title: String {
        switch self {
        case .standard: return L("기본")
        case .classic: return L("클래식")
        case .minimal: return L("미니멀")
        case .neon: return L("네온")
        case .ring: return L("링")
        case .diamond: return L("다이아몬드")
        }
    }
}

// Store opaque sRGB independently of the system appearance and color panel.
struct RGB: Codable, Equatable {
    let red, green, blue: UInt8

    init(_ hex: Int) {
        red = UInt8(truncatingIfNeeded: hex >> 16)
        green = UInt8(truncatingIfNeeded: hex >> 8)
        blue = UInt8(truncatingIfNeeded: hex)
    }

    init?(_ color: NSColor) {
        guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
        func byte(_ component: CGFloat) -> UInt8 {
            UInt8((min(1, max(0, component)) * 255).rounded())
        }
        red = byte(rgb.redComponent)
        green = byte(rgb.greenComponent)
        blue = byte(rgb.blueComponent)
    }

    var hex: Int { Int(red) << 16 | Int(green) << 8 | Int(blue) }
    var color: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255,
                blue: CGFloat(blue) / 255, alpha: 1)
    }
    var border: CGFloat {
        (0.299 * Double(red) + 0.587 * Double(green) + 0.114 * Double(blue)) > 140 ? 0 : 1
    }
}

struct DotOptions: Equatable, Codable {
    static let barLengths = 6.0...20.0
    static let transitionDuration = 0.16

    var contrast = 100
    var diameter: Double = 6
    var offset: Double = 0
    var dimBackground = true
    var mode = ColorMode.automatic
    var style = IndicatorStyle.standard
    var activeColor = RGB(0x00CEFF)
    var backgroundColor = RGB(0xFFFFFF)
    var activeSource = ActiveColorSource.automatic
    var showBorder = true
    // Zero follows the original size-dependent bar length.
    var barLength: Double = 0
    var perIconContrast = false
    var animateFocus = true

    func animatesFocus(reduceMotion: Bool) -> Bool {
        animateFocus && !reduceMotion
    }

    static func load(from preferences: UserDefaults = .standard) -> Self {
        var value = Self()
        if preferences.object(forKey: "dotContrast") != nil {
            value.contrast = min(100, max(0, preferences.integer(forKey: "dotContrast")))
        }
        if preferences.object(forKey: "dotDiameter") != nil {
            value.diameter = min(10, max(3, (preferences.double(forKey: "dotDiameter") * 2).rounded() / 2))
        }
        value.offset = min(15, max(-15, (preferences.double(forKey: "dotOffset") * 2).rounded() / 2))
        if preferences.object(forKey: "dimBackground") != nil {
            value.dimBackground = preferences.bool(forKey: "dimBackground")
        }
        if let mode = preferences.string(forKey: "colorMode").flatMap(ColorMode.init) { value.mode = mode }
        if let style = preferences.string(forKey: "indicatorStyle").flatMap(IndicatorStyle.init) { value.style = style }
        func color(_ key: String, fallback: RGB) -> RGB {
            guard let hex = preferences.object(forKey: key) as? Int, (0...0xFFFFFF).contains(hex) else { return fallback }
            return RGB(hex)
        }
        value.activeColor = color("activeColor", fallback: value.activeColor)
        value.backgroundColor = color("backgroundColor", fallback: value.backgroundColor)
        if let source = preferences.string(forKey: "activeSource").flatMap(ActiveColorSource.init) {
            value.activeSource = source
        }
        value.showBorder = preferences.object(forKey: "showBorder") as? Bool ?? true
        value.perIconContrast = preferences.bool(forKey: "perIconContrast")
        value.animateFocus = preferences.object(forKey: "animateFocus") as? Bool ?? true
        let length = preferences.double(forKey: "barLength")
        if barLengths.contains(length) { value.barLength = length }
        return value
    }

    private var values: [String: AnyHashable] {
        ["dotContrast": contrast, "dotDiameter": diameter, "dotOffset": offset,
         "dimBackground": dimBackground, "colorMode": mode.rawValue, "indicatorStyle": style.rawValue,
         "activeColor": activeColor.hex, "backgroundColor": backgroundColor.hex,
         "activeSource": activeSource.rawValue, "showBorder": showBorder, "barLength": barLength,
         "perIconContrast": perIconContrast, "animateFocus": animateFocus]
    }

    func save(to preferences: UserDefaults = .standard, missingOnly: Bool = false, since previous: Self? = nil) {
        let old = previous?.values
        for (key, value) in values where old?[key] != value {
            if missingOnly && preferences.object(forKey: key) != nil { continue }
            preferences.set(value.base, forKey: key)
        }
    }

    static func clear(_ preferences: UserDefaults) {
        for key in Self().values.keys { preferences.removeObject(forKey: key) }
    }

    var effectiveSource: ActiveColorSource {
        mode == .manual && activeSource == .automatic ? .custom : activeSource
    }

    var length: Double {
        min(Self.barLengths.upperBound, max(lengthRange.lowerBound, barLength == 0 ? diameter * 2 : barLength))
    }

    var lengthRange: ClosedRange<Double> {
        max(Self.barLengths.lowerBound, diameter + 0.5)...Self.barLengths.upperBound
    }

    var insetRange: ClosedRange<Double> {
        let margin = max(3.5, (diameter.rounded(.up) + 1) / 2)
        return margin...(22 - margin)
    }

    func inset(from native: Double) -> Double {
        min(insetRange.upperBound, max(insetRange.lowerBound, native + offset))
    }

    func strength(background: Bool) -> Double {
        Double(contrast) / 100 * (dimBackground && background ? 0.5 : 1)
    }
}

// Backups through 1.4.2 only contain the first four keys.
extension DotOptions {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        contrast = try values.decode(Int.self, forKey: .contrast)
        diameter = try values.decode(Double.self, forKey: .diameter)
        offset = try values.decode(Double.self, forKey: .offset)
        dimBackground = try values.decode(Bool.self, forKey: .dimBackground)
        mode = try values.decodeIfPresent(ColorMode.self, forKey: .mode) ?? mode
        style = try values.decodeIfPresent(IndicatorStyle.self, forKey: .style) ?? style
        activeColor = try values.decodeIfPresent(RGB.self, forKey: .activeColor) ?? activeColor
        backgroundColor = try values.decodeIfPresent(RGB.self, forKey: .backgroundColor) ?? backgroundColor
        activeSource = try values.decodeIfPresent(ActiveColorSource.self, forKey: .activeSource) ?? activeSource
        showBorder = try values.decodeIfPresent(Bool.self, forKey: .showBorder) ?? showBorder
        perIconContrast = try values.decodeIfPresent(Bool.self, forKey: .perIconContrast) ?? perIconContrast
        animateFocus = try values.decodeIfPresent(Bool.self, forKey: .animateFocus) ?? animateFocus
        barLength = try values.decodeIfPresent(Double.self, forKey: .barLength) ?? barLength
    }
}

// Keep UI updates synchronous. Only coalesce changes from continuous controls.
@MainActor
final class OptionWriter {
    private let preferences: UserDefaults
    private(set) var saved: DotOptions
    private var pending: Task<Void, Never>?

    init(_ preferences: UserDefaults) {
        self.preferences = preferences
        saved = DotOptions.load(from: preferences)
    }

    func update(_ options: DotOptions, from old: DotOptions) {
        var adjusted = old
        adjusted.contrast = options.contrast
        adjusted.diameter = options.diameter
        adjusted.offset = options.offset
        adjusted.barLength = options.barLength
        guard adjusted == options else { flush(options); return }
        pending?.cancel()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            self?.flush(options)
        }
    }

    func flush(_ options: DotOptions) {
        pending?.cancel()
        pending = nil
        guard options != saved else { return }
        options.save(to: preferences, since: saved)
        saved = options
    }
}

// Select just one item. Bundle paths can differ between the Dock and NSWorkspace
// (for example, a system app or a symlink). Never guess between duplicate names.
struct Focus: Equatable {
    let path: String?
    let bundleID: String?
    let title: String?

    init(path: String?, bundleID: String?, title: String? = nil) {
        self.path = path
        self.bundleID = bundleID
        self.title = title
    }

    private var names: Set<String> {
        let file = path.map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent }
        return Set([title, file].compactMap { name in
            guard let name, !name.isEmpty else { return nil }
            return name.precomposedStringWithCanonicalMapping.lowercased()
        })
    }

    // Resolve exact paths and bundle IDs in one pass when reusing a whole row.
    // Only unmatched items need the more expensive localized-name fallback.
    static func previousIndices(from old: [Focus], to new: [Focus]) -> [Int?] {
        var paths = [String: [Int]](), ids = [String: [Int]]()
        for (i, app) in old.enumerated() {
            if let path = app.path, !path.isEmpty { paths[path, default: []].append(i) }
            if let id = app.bundleID, !id.isEmpty { ids[id, default: []].append(i) }
        }
        var used = Set<Int>()
        return new.map { app in
            let candidates = app.path.flatMap { paths[$0] } ?? app.bundleID.flatMap { ids[$0] }
            let index: Int?
            if let candidates {
                index = candidates.count == 1 ? candidates.first : nil
            } else {
                index = app.index(in: old)
            }
            guard let index, used.insert(index).inserted else { return nil }
            return index
        }
    }

    private func score(_ other: Focus) -> Int {
        if let path, !path.isEmpty, path == other.path { return 3 }
        if let id = bundleID, !id.isEmpty, let otherID = other.bundleID, !otherID.isEmpty {
            return id == otherID ? 2 : 0
        }
        return names.isDisjoint(with: other.names) ? 0 : 1
    }

    func index(in apps: [Focus]) -> Int? {
        let scores = apps.map { score($0) }
        guard let best = scores.max(), best > 0, let i = scores.firstIndex(of: best),
              scores.lastIndex(of: best) == i else { return nil }
        return i
    }
}

struct Mark {
    let size: CGSize
    let color: NSColor
    let opacity: Double
    let border: NSColor?
    let style: IndicatorStyle
    let active: Bool

    init(active: Bool, edge: Edge, ink: Ink, options: DotOptions, hasFocus: Bool = true) {
        self.active = active
        style = options.style
        let strength = options.strength(background: hasFocus && !active)
        let d = options.diameter
        let length, thickness: CGFloat
        switch style {
        case .standard:
            length = active ? options.length : d
            thickness = d
        case .minimal:
            length = active ? options.length : max(4, options.length * 0.65)
            thickness = max(1.5, d * (active ? 0.5 : 0.3))
        default:
            length = d
            thickness = d
        }
        size = edge == .bottom ? CGSize(width: length, height: thickness) : CGSize(width: thickness, height: length)
        let outline: CGFloat
        if options.mode == .manual || (active && options.effectiveSource != .automatic) {
            let selected = active ? options.activeColor : options.backgroundColor
            let rgb = active && options.effectiveSource == .accent ? RGB(NSColor.controlAccentColor) ?? selected : selected
            color = rgb.color
            outline = rgb.border
            opacity = strength
        } else {
            let shade = 0.55 * (1 - strength)
            let gray = ink == .white ? 1 - shade : shade
            color = NSColor(srgbRed: gray, green: gray, blue: gray, alpha: 1)
            outline = ink == .white ? 0 : 1
            opacity = min(1, 2 * strength)
        }
        border = options.showBorder ? NSColor(white: outline, alpha: 0.8) : nil
    }

    var glow: Bool { style == .neon }

    // Use the same even-odd fill for the preview and the overlay. Keep a
    // transparent center in outlined shapes, including on patterned Docks.
    var path: CGPath { path(active: active, forAnimation: false) }

    func path(active: Bool, forAnimation: Bool) -> CGPath {
        let rect = CGRect(origin: .zero, size: size)
        let path = CGMutablePath()
        func diamond(_ r: CGRect) {
            path.move(to: CGPoint(x: r.midX, y: r.minY))
            path.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            path.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            path.addLine(to: CGPoint(x: r.minX, y: r.midY))
            // An implicit closing edge can split off when the inner diamond
            // collapses. Keep four explicit edges even at zero size.
            if forAnimation { path.addLine(to: CGPoint(x: r.midX, y: r.minY)) }
            path.closeSubpath()
        }
        let d = min(rect.width, rect.height)
        // Match path elements during interpolation only. A collapsed subpath
        // can otherwise change the fill test at the exact center of a mark.
        let center = CGRect(x: rect.midX, y: rect.midY, width: 0, height: 0)
        switch style {
        case .ring:
            path.addEllipse(in: rect)
            path.addEllipse(in: rect.insetBy(dx: d * 0.18, dy: d * 0.18))
            if active { path.addEllipse(in: rect.insetBy(dx: d * 0.32, dy: d * 0.32)) }
            else if forAnimation { path.addEllipse(in: center) }
        case .diamond:
            diamond(rect)
            if !active { diamond(rect.insetBy(dx: d * 0.22, dy: d * 0.22)) }
            else if forAnimation { diamond(center) }
        default:
            path.addRoundedRect(in: rect, cornerWidth: d / 2, cornerHeight: d / 2)
        }
        return path
    }

    func lineWidth(scale: CGFloat) -> CGFloat {
        guard border != nil else { return 0 }
        let limit = style == .ring || style == .diamond ? 0.075 : 0.25
        return min(1 / scale, min(size.width, size.height) * limit)
    }
}
