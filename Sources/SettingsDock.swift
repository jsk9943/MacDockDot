import SwiftUI

struct IndicatorSample: View {
    let mark: Mark
    @Environment(\.displayScale) private var scale

    var body: some View {
        let path = Path(mark.path)
        let color = Color(nsColor: mark.color)
        path.fill(color, style: FillStyle(eoFill: true))
            .overlay {
                if let border = mark.border {
                    path.stroke(Color(nsColor: border),
                                style: StrokeStyle(lineWidth: mark.lineWidth(scale: scale), lineJoin: .round))
                }
            }
            .shadow(color: mark.glow ? color.opacity(0.9) : .clear, radius: 1.5)
            .frame(width: mark.size.width, height: mark.size.height)
            .opacity(mark.opacity)
    }
}

// Keep the preview canvas fixed while the indicator changes inside it.
private struct PreviewIndicator: NSViewRepresentable {
    let mark: Mark
    let motionEnabled: Bool
    @Environment(\.displayScale) private var scale

    func makeCoordinator() -> IndicatorLayer { IndicatorLayer() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.layer = CALayer()
        view.wantsLayer = true
        let shape = context.coordinator.shape
        shape.position = CGPoint(x: 28, y: 11)
        view.layer?.addSublayer(shape)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        context.coordinator.apply(mark, scale: scale, motionEnabled: motionEnabled)
        CATransaction.commit()
    }
}

// A self-contained sample desktop. Never read the user's wallpaper or launch an app.
struct SettingsDock: View {
    @ObservedObject private var language = LanguageStore.shared
    let options: DotOptions
    let native: Double
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var previewScheme: ColorScheme?
    @ViewState private var active = 1
    @ViewState private var hovered: Int?
    private var dark: Bool { (previewScheme ?? scheme) == .dark }

    private static let icons: [(name: String, image: NSImage)] = [
        ("Finder", "/System/Library/CoreServices/Finder.app"),
        ("Safari", "/Applications/Safari.app"),
        ("메시지", "/System/Applications/Messages.app"),
        ("메일", "/System/Applications/Mail.app"),
        ("사진", "/System/Applications/Photos.app"),
        ("메모", "/System/Applications/Notes.app")
    ].map { name, path in
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        return (name, NSWorkspace.shared.icon(forFile: url.path))
    }

    private func icon(_ i: Int) -> some View {
        let app = Self.icons[i]
        let mark = Mark(active: i == active, edge: .bottom, ink: dark ? .white : .black, options: options)
        return Button {
            active = i
        } label: {
            VStack(spacing: -6) {
                Image(nsImage: app.image).resizable().frame(width: 56, height: 56)
                    .offset(y: hovered == i ? -3 : 0)
                PreviewIndicator(mark: mark, motionEnabled: options.animatesFocus(reduceMotion: reduceMotion))
                    .frame(width: 56, height: 22)
                    .offset(y: 11 - options.inset(from: native))
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in hovered = inside ? i : (hovered == i ? nil : hovered) }
        .help(L("활성 앱 미리보기 · %@", L(app.name)))
        .accessibilityLabel(L("%@ 미리보기", L(app.name)))
        .accessibilityAddTraits(i == active ? .isSelected : [])
    }

    private var lighting: some View {
        HStack(spacing: 2) {
            ForEach([ColorScheme.light, .dark], id: \.self) { mode in
                let selected = (mode == .dark) == dark
                let name = mode == .light ? L("밝은 배경") : L("어두운 배경")
                Button { previewScheme = mode } label: {
                    Image(systemName: mode == .light ? "sun.max.fill" : "moon.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 30, height: 23)
                        .foregroundStyle(selected ? Color.black.opacity(0.8) : .white)
                        .background(selected ? Color.white : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain).help(name).accessibilityLabel(name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.black.opacity(0.27), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.24)))
    }

    var body: some View {
        GeometryReader { bounds in
            HStack(spacing: 4) {
                ForEach(Self.icons.indices, id: \.self) { icon($0) }
            }
            .padding(.horizontal, 12)
            .padding(.top, 7)
            .background {
                let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                shape.fill(dark ? Color.black.opacity(0.42) : Color.white.opacity(0.52))
                    .background {
                        Color.clear.overlay {
                            PreviewSky(dark: dark)
                                .frame(width: bounds.size.width, height: bounds.size.height)
                                .offset(y: -10)
                                .blur(radius: 14)
                        }.clipShape(shape)
                    }
                    .overlay(shape.strokeBorder(.white.opacity(dark ? 0.28 : 0.65), lineWidth: 1))
                    .shadow(color: .black.opacity(0.17), radius: 12, y: 6)
            }
            .padding(.top, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(PreviewSky(dark: dark))
        .overlay(alignment: .topTrailing) { lighting.padding(12) }
        .frame(height: 164)
        .clipped()
    }
}

private struct PreviewSky: View {
    let dark: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            func paint(_ path: Path, _ colors: [Int], from: CGPoint, to: CGPoint) {
                context.fill(path, with: .linearGradient(Gradient(colors: colors.map {
                    Color(nsColor: RGB($0).color)
                }), startPoint: from, endPoint: to))
            }
            let sky = Path(CGRect(origin: .zero, size: size))
            paint(sky, dark ? [0x101947, 0x504C9F, 0xDE879F] : [0x67ACF6, 0xB2CBFC, 0xFFCBAD],
                  from: .zero, to: point(0.03, 0.8))
            let sun = point(0.119, 0.375)
            let glow = dark ? Color.white : Color(red: 1, green: 0.88, blue: 0.68)
            context.fill(sky, with: .radialGradient(Gradient(colors: [
                glow.opacity(dark ? 0.24 : 0.95), glow.opacity(0)
            ]), center: sun, startRadius: 6, endRadius: dark ? 56 : 150))
            if dark {
                for i in 1...48 {
                    let p = point(Double(i * 71 % 109) / 109, Double(i * i % 83) / 150)
                    let r = i.isMultiple(of: 5) ? 0.95 : 0.55
                    context.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: 2*r, height: 2*r)),
                                 with: .color(.white.opacity(0.72)))
                }
            }
            let radius: CGFloat = dark ? 10 : 14
            context.fill(Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius,
                                                width: radius * 2, height: radius * 2)),
                         with: .color(dark ? .white : Color(red: 1, green: 0.99, blue: 0.9)))
            func ridge(_ start: Double, _ end: Double, _ a: CGPoint, _ b: CGPoint, _ colors: [Int]) {
                var path = Path()
                path.move(to: point(0, start))
                path.addCurve(to: point(1, end), control1: a, control2: b)
                path.addLine(to: point(1, 1))
                path.addLine(to: point(0, 1))
                path.closeSubpath()
                paint(path, colors, from: point(0, start), to: point(1, end))
            }
            ridge(0.54, 0.28, point(0.32, 1.04), point(0.65, 0.04),
                  dark ? [0x7864A7, 0x35368B] : [0xF2BCCC, 0x8885E2])
            ridge(0.69, 0.48, point(0.29, 0.18), point(0.62, 1.01),
                  dark ? [0x484790, 0x302C78] : [0x938CE1, 0x4973D4])
            ridge(0.84, 0.59, point(0.38, 0.32), point(0.68, 1.28),
                  dark ? [0x212669, 0x192153] : [0x4263C5, 0x2398E4])
            ridge(0.72, 0.85, point(0.33, 1.4), point(0.66, 0.54),
                  dark ? [0x131940, 0x0F1537] : [0x2548A6, 0x31489F])
        }
        .accessibilityHidden(true)
    }
}
