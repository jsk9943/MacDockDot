import Foundation

struct DotOptions: Equatable {
    var contrast = 100
    var offset: Double = 0
    var dimBackground = true

    static func load(from preferences: UserDefaults = .standard) -> Self {
        var value = Self()
        if preferences.object(forKey: "dotContrast") != nil {
            value.contrast = min(100, max(0, preferences.integer(forKey: "dotContrast")))
        }
        value.offset = min(15, max(-15, (preferences.double(forKey: "dotOffset") * 2).rounded() / 2))
        if preferences.object(forKey: "dimBackground") != nil {
            value.dimBackground = preferences.bool(forKey: "dimBackground")
        }
        return value
    }

    func save(to preferences: UserDefaults = .standard) {
        preferences.set(contrast, forKey: "dotContrast")
        preferences.set(offset, forKey: "dotOffset")
        preferences.set(dimBackground, forKey: "dimBackground")
    }

    func inset(from native: Double) -> Double {
        min(18.5, max(3.5, native + offset))
    }

    func strength(for app: Focus, front: Focus?) -> Double {
        strength(background: front.map { !app.matches($0) } ?? false)
    }

    func strength(background: Bool) -> Double {
        Double(contrast) / 100 * (dimBackground && background ? 0.5 : 1)
    }
}

struct RGB: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    static let white = RGB(red: 1, green: 1, blue: 1)
    static let black = RGB(red: 0, green: 0, blue: 0)

    func mixed(with ink: Ink, strength: Double) -> RGB {
        let fg = ink == .white ? strength : 0
        let bg = 1 - strength
        return RGB(red: red * bg + fg, green: green * bg + fg, blue: blue * bg + fg)
    }
}

struct Palette: Equatable {
    let ink: Ink
    let background: RGB
    let nativeBackground: RGB
}

struct Focus: Equatable {
    let path: String?
    let bundleID: String?
    func matches(_ other: Focus) -> Bool {
        if let path, path == other.path { return true }
        return bundleID?.isEmpty == false && bundleID == other.bundleID
    }
}
