import AppKit
import SwiftUI

struct PermissionProgress: Equatable {
    static let contentSize = CGSize(width: 390, height: 590)
    var dock = DockAccess.State.missing
    var screen = false
    var mode = ColorMode.automatic

    var next: PrivacyRepair? {
        if dock != .ready { return .dock }
        return mode.needsScreen && !screen ? .screen : nil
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
    enum Example { case enable, add }
    @Published var example = Example.enable {
        didSet { if oldValue != example { copied = false } }
    }
    @Published var copied = false
    @Published var failed = false
    private var guiding = false
    @Published private(set) var opened: PrivacyRepair?
    private var lastOrigin: CGPoint?
    private var userMoved = false

    func refresh(dock: DockAccess.State, screen: Bool, mode: ColorMode, window: NSPanel) {
        let state = PermissionProgress(dock: dock, screen: screen, mode: mode)
        if progress.mode != mode { stop(window) }
        if state != progress {
            if progress.next != state.next || state.dock == .denied {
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
    @ObservedObject private var language = LanguageStore.shared
    @ObservedObject var guide: PermissionGuide
    let selectMode: (ColorMode) -> Void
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
            Text(label).font(.headline).fixedSize()
        }
        .foregroundStyle(done ? Color.green : guide.progress.next == step ? Color.accentColor : Color.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(done ? L("%@ 허용됨", label) : L("%@ 미허용", label))
    }

    private func pane(_ step: PrivacyRepair) -> String {
        if step == .screen { return L("화면 및 시스템 오디오 녹음") }
        return scoped ? L("시스템 및 앱 보호 기능 오버라이드") : L("손쉬운 사용")
    }

    private func instruction(_ step: PrivacyRepair) -> String {
        switch example {
        case .add:
            return L("아래에서 앱 경로를 복사한 뒤 목록 아래 +를 누르세요. 파일 선택 창에서 ⇧⌘G를 누르고 경로를 붙여 넣으세요.")
        case .enable:
            if step == .screen { return L("MacDockDots의 화면 기록을 켜세요. 종료 후 다시 열라는 메시지가 나오면 다시 여세요.") }
            if scoped { return L("MacDockDots를 켜세요. ‘앱 선택’으로 Dock을 허용해도 실제 접근이 거부될 수 있습니다. 앱이 직접 연결을 확인합니다.") }
            return L("목록에서 MacDockDots 오른쪽 스위치를 켜세요. Mac에서 인증을 요청하면 승인하세요.")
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
                Text(L("예시")).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                if example == .add {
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
            Text(step == .dock ? L("Dock 접근 허용") : L("화면 기록 허용")).font(.title2.bold())
            Text(step == .dock ? L("실행 중인 앱과 Dock 아이콘 위치를 확인합니다.") :
                    L("점 주변의 밝기만 읽습니다. 화면은 저장하거나 전송하지 않습니다."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker(L("안내할 위치"), selection: $guide.example) {
                Text(L("스위치 켜기")).tag(Example.enable)
                Text(L("목록에 없을 때")).tag(Example.add)
            }
            .labelsHidden().pickerStyle(.segmented)
            illustration(step)
            Text(instruction(step)).fixedSize(horizontal: false, vertical: true)
            if example != .enable {
                Button {
                    let path = Bundle.main.bundleURL.path
                    NSPasteboard.general.clearContents()
                    guide.copied = NSPasteboard.general.setString(path, forType: .string)
                } label: {
                    Label(guide.copied ? L("경로 복사됨") : L("MacDockDots 경로 복사"),
                          systemImage: guide.copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.link)
            } else if guide.opened == step && !guide.failed {
                HStack {
                    Text(L("이미 켰는데 그대로인가요?")).foregroundStyle(.secondary)
                    Button(L("앱 다시 실행"), action: restart).buttonStyle(.link)
                }.font(.callout)
            }
            Spacer(minLength: 0)
            if guide.failed {
                Text(L("시스템 설정 → 개인정보 보호 및 보안 → %@을 직접 여세요.", pane(step)))
                    .foregroundStyle(.orange).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            Button { open(step) } label: {
                Label(guide.opened == step ? L("시스템 설정 다시 열기") : step == .dock ? L("Dock 접근 설정 열기") : L("화면 기록 설정 열기"),
                      systemImage: "gearshape").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            HStack {
                Menu(L("도움말")) {
                    Button(L("Finder에서 앱 보기"), action: reveal)
                    Button(L("앱 다시 실행"), action: restart)
                    Button(L("권한 등록 복구…"), action: repair)
                }
                .fixedSize()
                Spacer()
                Button(L("나중에"), action: close)
            }
        }
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L("Dock이 접근을 거부했습니다"), systemImage: "lock.trianglebadge.exclamationmark")
                .font(.title2.bold())
            Text(L("권한이 등록되어 있지만 Dock 아이콘 목록을 읽을 수 없습니다. 자동 대비와 수동 색상 모두 이 목록이 필요합니다."))
            if scoped {
                Text(L("‘앱 선택’으로 Dock만 허용한 경우")).font(.headline)
                Text(L("시스템 설정에서 MacDockDots의 접근 범위를 확인하세요. 선택 창이 보이지 않으면 이 앱만 목록에서 제거한 후 다시 추가할 수 있습니다."))
                Text(L("‘시스템 및 앱 보호 기능 오버라이드 허용’은 Mac과 다른 앱도 제어할 수 있는 권한입니다. 앱을 신뢰하고 동의할 때만 선택하세요."))
                    .foregroundStyle(.secondary)
            } else {
                Text(L("손쉬운 사용에서 현재 실행 중인 MacDockDots의 권한을 확인하고 앱을 다시 실행하세요."))
            }
            Button(L("Finder에서 앱 보기"), action: reveal).buttonStyle(.link)
            Spacer(minLength: 0)
            if guide.failed {
                Text(L("시스템 설정 → 개인정보 보호 및 보안 → %@", pane(.dock))).font(.callout)
            }
            Button { open(.dock) } label: {
                Label(L("Dock 접근 설정 열기"), systemImage: "gearshape").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
            HStack {
                Button(L("앱 다시 실행"), action: restart)
                Spacer()
                Button(L("닫기"), action: close)
            }
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(L("언어"), systemImage: "globe").foregroundStyle(.secondary)
                Spacer()
                LanguagePicker()
            }
            Picker(L("색상 모드"), selection: Binding(get: { guide.progress.mode }, set: selectMode)) {
                Text(L("자동 대비")).tag(ColorMode.automatic)
                Text(L("수동 색상 · 화면 기록 없이")).tag(ColorMode.manual)
            }
            .labelsHidden().pickerStyle(.segmented)
            HStack {
                badge(L("Dock 접근"), .dock, done: guide.progress.dock == .ready)
                Rectangle().fill(.secondary.opacity(0.3)).frame(height: 1).padding(.horizontal, 6)
                if guide.progress.mode.needsScreen {
                    badge(L("화면 기록"), .screen, done: guide.progress.screen)
                } else {
                    Text(L("화면 기록 불필요")).fixedSize().foregroundStyle(.secondary)
                }
            }
            Divider()
            if guide.progress.dock == .denied {
                denied
            } else if guide.progress.dock == .waiting || guide.progress.dock == .checking {
                Spacer()
                ProgressView().controlSize(.small)
                Text(L(guide.progress.dock.message))
                Text(L("Dock이 응답하면 자동으로 다시 확인합니다.")).foregroundStyle(.secondary)
                Spacer()
                Button(L("닫기"), action: close)
            } else if let step = guide.progress.next {
                instructions(step)
            } else {
                Spacer()
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
                Text(guide.progress.mode.needsScreen ? L("두 권한을 모두 허용했습니다") : L("Dock 접근을 허용했습니다"))
                    .font(.title2.bold())
                if guide.progress.mode == .manual {
                    Text(L("점이 겹치면 시스템 설정 → 데스크탑 및 Dock에서 ‘열려 있는 응용 프로그램에 대한 표시기 보기’를 끄세요."))
                        .multilineTextAlignment(.center)
                }
                Label { Text(L("메뉴 막대 아이콘에서 인디케이터 색상과 스타일을 바꿀 수 있습니다.")) } icon: { Image(nsImage: AppArtwork.menuIcon()) }
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                Spacer()
                Button(L("완료"), action: close).controlSize(.large).buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: PermissionProgress.contentSize.width, height: PermissionProgress.contentSize.height)
    }
}
