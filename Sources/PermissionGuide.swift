import AppKit
import SwiftUI

struct PermissionProgress: Equatable {
    static let contentSize = CGSize(width: 356, height: 500)
    var dock = false
    var screen = false

    var next: PrivacyRepair? {
        if !dock { return .dock }
        return screen ? nil : .screen
    }

    static func origin(for size: CGSize, beside settings: CGRect?, within visible: CGRect) -> CGPoint {
        let bounds = visible.insetBy(dx: 12, dy: 12)
        let right = bounds.maxX - size.width
        let top = bounds.maxY - size.height
        guard let settings else { return CGPoint(x: max(bounds.minX, right), y: max(bounds.minY, top)) }
        let x: CGFloat
        if settings.maxX + 12 <= right {
            x = settings.maxX + 12
        } else if settings.minX - 12 - size.width >= bounds.minX {
            x = settings.minX - 12 - size.width
        } else {
            // When the screen is narrow, prefer overlapping the sidebar to
            // obscuring the switches on the right side of the privacy pane.
            x = bounds.minX
        }
        return CGPoint(x: x, y: max(bounds.minY, min(top, settings.maxY - size.height)))
    }
}

@MainActor
final class PermissionGuide: ObservableObject {
    @Published private(set) var progress = PermissionProgress()
    enum Example { case enable, add, target }
    @Published var example = Example.enable {
        didSet { if oldValue != example { copied = false } }
    }
    @Published var copied = false
    @Published var failed = false
    private var guiding = false
    @Published private(set) var opened: PrivacyRepair?
    private var lastOrigin: CGPoint?
    private var userMoved = false

    func refresh(dock: Bool, screen: Bool, window: NSPanel) {
        let state = PermissionProgress(dock: dock, screen: screen)
        if state != progress {
            if progress.next != state.next {
                failed = false
                example = .enable
                copied = false
                opened = nil
            }
            progress = state
        }
        guard guiding, window.isVisible else { return }
        let app = NSWorkspace.shared.frontmostApplication
        let settingsActive = app?.bundleIdentifier == "com.apple.systempreferences"
        let isOwnApp = app?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        let level: NSWindow.Level = settingsActive || isOwnApp ? .floating : .normal
        if window.level != level { window.level = level }
        guard settingsActive, let app, let primary = NSScreen.screens.first else { return }
        if let lastOrigin, window.frame.origin != lastOrigin { userMoved = true }
        guard !userMoved, NSEvent.pressedMouseButtons == 0 else { return }

        // Only window geometry is needed. No access to Settings' controls,
        // window contents or screen pixels, even before the first grant.
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let frame = list.compactMap { entry -> CGRect? in
            guard entry[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier,
                  entry[kCGWindowLayer as String] as? Int == 0,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds),
                  rect.width > 450, rect.height > 350 else { return nil }
            return CGRect(x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        }.max { $0.width * $0.height < $1.width * $1.height }
        let screen = NSScreen.screens.first { screen in
            frame.map { screen.frame.contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false
        } ?? window.screen ?? primary
        position(window, beside: frame, on: screen)
    }

    private func position(_ window: NSPanel, beside frame: CGRect?, on screen: NSScreen) {
        let origin = PermissionProgress.origin(for: window.frame.size, beside: frame, within: screen.visibleFrame)
        if window.frame.origin != origin { window.setFrameOrigin(origin) }
        lastOrigin = window.frame.origin
    }

    func start(_ window: NSPanel, service: PrivacyRepair) {
        opened = service
        failed = false
        if !guiding, let screen = window.screen ?? NSScreen.main {
            userMoved = false
            position(window, beside: nil, on: screen)
        }
        guiding = true
        window.level = .floating
    }

    func stop(_ window: NSPanel) {
        guiding = false
        opened = nil
        example = .enable
        copied = false
        failed = false
        window.level = .normal
    }
}

struct PermissionGuideView: View {
    @ObservedObject var guide: PermissionGuide
    let open: (PrivacyRepair) -> Void
    let reveal: () -> Void
    let restart: () -> Void
    let repair: () -> Void
    let close: () -> Void

    private typealias Example = PermissionGuide.Example
    private var example: Example { guide.example }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var scoped: Bool {
        if #available(macOS 27.3, *) { return true }
        return false
    }

    private func badge(_ label: String, _ step: PrivacyRepair, done: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: done ? "checkmark.circle.fill" : step == .dock ? "1.circle.fill" : "2.circle.fill")
                .font(.title3)
            Text(label).font(.headline)
        }
        .foregroundStyle(done ? Color.green : guide.progress.next == step ? Color.accentColor : Color.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label + (done ? " 허용됨" : " 미허용"))
    }

    private func pane(_ step: PrivacyRepair) -> String {
        if step == .screen { return "화면 및 시스템 오디오 녹음" }
        return scoped ? "시스템 및 앱 보호 기능 오버라이드" : "손쉬운 사용"
    }

    private func instruction(_ step: PrivacyRepair) -> String {
        switch example {
        case .add:
            return "아래에서 앱 경로를 복사한 뒤 목록 아래 +를 누르세요. 파일 선택 창에서 ⇧⌘G를 누르고 경로를 붙여 넣으세요."
        case .target:
            return "‘앱 선택’을 누르고 Dock만 선택하세요. 찾기 어렵다면 파일 선택 창에서 ⇧⌘G로 경로를 붙여 넣으세요."
        case .enable:
            if step == .screen { return "MacDockDots의 화면 기록을 켜세요. 종료 후 다시 열라는 메시지가 나오면 다시 여세요." }
            if scoped { return "MacDockDots를 켜세요. 제어할 앱을 물어보면 ‘앱 선택’을 눌러 Dock만 선택하세요." }
            return "목록에서 MacDockDots 오른쪽 스위치를 켜세요. Mac에서 인증을 요청하면 승인하세요."
        }
    }

    private var pointer: some View {
        Image(systemName: "cursorarrow")
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(.white)
            .shadow(color: .black, radius: 1)
            .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
            .phaseAnimator(reduceMotion ? [false] : [false, true]) { icon, tap in
                icon.offset(x: tap ? 5 : 11, y: tap ? 8 : 15)
            } animation: { _ in .easeInOut(duration: 0.85) }
    }

    private func highlight<V: View>(@ViewBuilder content: () -> V) -> some View {
        content()
            .padding(5)
            .background(.blue.opacity(0.13), in: Capsule())
            .overlay {
                Capsule().strokeBorder(.blue, lineWidth: 2)
                pointer.offset(x: 5, y: 5)
            }
    }

    private func illustration(_ step: PrivacyRepair) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Image(systemName: "lock.shield")
                Text(pane(step)).font(.callout.weight(.medium))
                Spacer()
                Text("예시").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                if example == .target {
                    Text("제어할 앱").font(.headline)
                    Spacer()
                    highlight { Text("앱 선택").padding(.horizontal, 6) }
                } else if example == .add {
                    highlight { Image(systemName: "plus").frame(width: 19, height: 19) }
                    Image(systemName: "minus").foregroundStyle(.tertiary)
                } else {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30)
                    Text("MacDockDots").font(.headline)
                    Spacer()
                    highlight {
                        Capsule().fill(.secondary.opacity(0.55)).frame(width: 32, height: 19)
                            .overlay(alignment: .leading) { Circle().fill(.white).padding(2) }
                    }
                }
            }
            .frame(height: 36)
            .padding(.horizontal, 4)
        }
        .padding(14)
        .padding(.bottom, 5)
        .background(.background, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(.secondary.opacity(0.2)))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func instructions(_ step: PrivacyRepair) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(step == .dock ? "Dock 접근 허용" : "화면 기록 허용").font(.title2.bold())
            Text(step == .dock ? "실행 중인 앱과 Dock 아이콘 위치를 확인합니다." :
                    "점 주변의 밝기만 읽습니다. 화면은 저장하거나 전송하지 않습니다.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker("안내할 위치", selection: $guide.example) {
                Text("스위치 켜기").tag(Example.enable)
                Text("목록에 없을 때").tag(Example.add)
                if scoped && step == .dock { Text("Dock 선택").tag(Example.target) }
            }
            .labelsHidden().pickerStyle(.segmented)
            illustration(step)
            Text(instruction(step)).fixedSize(horizontal: false, vertical: true)
            if example != .enable {
                Button {
                    let path = example == .target ? "/System/Library/CoreServices/Dock.app" : Bundle.main.bundleURL.path
                    NSPasteboard.general.clearContents()
                    guide.copied = NSPasteboard.general.setString(path, forType: .string)
                } label: {
                    Label(guide.copied ? "경로 복사됨" : example == .target ? "Dock 경로 복사" : "MacDockDots 경로 복사",
                          systemImage: guide.copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.link)
            } else if guide.opened == step && !guide.failed {
                HStack {
                    Text("이미 켰는데 그대로인가요?").foregroundStyle(.secondary)
                    Button("앱 다시 실행", action: restart).buttonStyle(.link)
                }.font(.callout)
            }
            Spacer(minLength: 0)
            if guide.failed {
                Text("시스템 설정 → 개인정보 보호 및 보안 → \(pane(step))을 직접 여세요.")
                    .foregroundStyle(.orange).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            Button { open(step) } label: {
                Label(guide.opened == step ? "시스템 설정 다시 열기" : step == .dock ? "Dock 접근 설정 열기" : "화면 기록 설정 열기",
                      systemImage: "gearshape").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            HStack {
                Menu("도움말") {
                    Button("Finder에서 앱 보기", action: reveal)
                    Button("앱 다시 실행", action: restart)
                    Button("권한 등록 복구…", action: repair)
                }
                .fixedSize()
                Spacer()
                Button("나중에", action: close)
            }
        }
    }

    var body: some View {
        VStack(spacing: 15) {
            HStack {
                badge("Dock 접근", .dock, done: guide.progress.dock)
                Rectangle().fill(.secondary.opacity(0.3)).frame(height: 1).padding(.horizontal, 6)
                badge("화면 기록", .screen, done: guide.progress.screen)
            }
            Divider()
            if let step = guide.progress.next {
                instructions(step)
            } else {
                Spacer()
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
                Text("두 권한을 모두 허용했습니다").font(.title2.bold())
                Text("메뉴 막대의 \(Image(nsImage: AppArtwork.menuIcon())) 아이콘을 누르면 점의 크기와 대비를 조절할 수 있습니다.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                Spacer()
                Button("완료", action: close).controlSize(.large).buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: PermissionProgress.contentSize.width, height: PermissionProgress.contentSize.height)
    }
}
