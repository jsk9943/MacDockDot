import AppKit

enum AppArtwork {
    // The same three tiles and active bar as AppIcon, drawn at menu
    // scale so macOS can tint the silhouette on light and dark backgrounds.
    static func menuIcon() -> NSImage {
        let icon = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for x in [CGFloat(0), 6.5, 13] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 8, width: 5, height: 6),
                             xRadius: 1.4, yRadius: 1.4).fill()
            }
            for x in [CGFloat(1), 14] {
                NSBezierPath(ovalIn: NSRect(x: x, y: 3, width: 3, height: 3)).fill()
            }
            NSBezierPath(roundedRect: NSRect(x: 6, y: 3, width: 6, height: 3),
                         xRadius: 1.5, yRadius: 1.5).fill()
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "MacDockDots"
        return icon
    }
}
