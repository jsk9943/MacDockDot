import Foundation

struct DotOptions: Equatable, Codable {
    var contrast = 100
    var diameter: Double = 6
    var offset: Double = 0
    var dimBackground = true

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
        return value
    }

    private var values: [String: Any] {
        ["dotContrast": contrast, "dotDiameter": diameter, "dotOffset": offset,
         "dimBackground": dimBackground]
    }

    func save(to preferences: UserDefaults = .standard, missingOnly: Bool = false) {
        for (key, value) in values where !missingOnly || preferences.object(forKey: key) == nil {
            preferences.set(value, forKey: key)
        }
    }

    static func clear(_ preferences: UserDefaults) {
        for key in Self().values.keys { preferences.removeObject(forKey: key) }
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

struct Mark: Equatable {
    let size: CGSize
    let gray: Double
    let opacity: Double
    let border: Double

    init(active: Bool, edge: Edge, ink: Ink, options: DotOptions, hasFocus: Bool = true) {
        let strength = options.strength(background: hasFocus && !active)
        let d = options.diameter
        let length = active ? min(16, d * 2) : d
        size = edge == .bottom ? CGSize(width: length, height: d) : CGSize(width: d, height: length)
        // Use the same neutral tone for all dots in the same state. Fade the
        // final stretch to transparent so 0% never leaves a flat grey circle.
        let shade = 0.55 * (1 - strength)
        gray = ink == .white ? 1 - shade : shade
        opacity = min(1, 2 * strength)
        border = ink == .white ? 0 : 1
    }
}
