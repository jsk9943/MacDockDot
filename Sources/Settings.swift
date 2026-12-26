import SwiftUI
import ServiceManagement

// Select the property wrapper on Command Line Tools SDKs that lack SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

struct IndicatorStatus: Equatable {
    var key = "준비 중…"
    var count: Int?
    var title: String {
        guard let count else { return L(key) }
        let apps = count == 1 ? L("앱 1개") : L("앱 %@개", String(count))
        return L(key, apps)
    }
}

@MainActor
final class SettingsModel: ObservableObject {
    private let writer: OptionWriter
    let colors = IndicatorColorPanel()
    let updates = Updates()

    init(preferences: UserDefaults = .standard) {
        let writer = OptionWriter(preferences)
        self.writer = writer
        options = writer.saved
    }

    @Published var options: DotOptions {
        didSet {
            guard options != oldValue else { return }
            writer.update(options, from: oldValue)
            changed(oldValue)
        }
    }
    @Published var native: Double = 8
    @Published var status = IndicatorStatus()
    var changed: (DotOptions) -> Void = { _ in }
    var permissions: () -> Void = {}
    var about: () -> Void = {}
    var manage: () -> Void = {}
    var setLogin: (Bool) -> Void = { _ in }
    @Published var loginStatus = LoginItem.main.status()

    func flushOptions() { writer.flush(options) }

    func refreshLogin() {
        let status = LoginItem.main.status()
        if status != loginStatus { loginStatus = status }
    }
}

struct SettingsView: View {
    @ObservedObject private var language = LanguageStore.shared
    @ObservedObject var model: SettingsModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState var section = Section.design
    @ViewState private var hovered: IndicatorStyle?
    @ViewState private var confirmingReset = false

    enum Section: String, CaseIterable {
        case design = "디자인"
        case adjustments = "세부 조절"
        case general = "일반"
        case updates = "업데이트"

        var symbol: String {
            switch self {
            case .design: return "paintpalette"
            case .adjustments: return "slider.horizontal.3"
            case .general: return "gearshape"
            case .updates: return "arrow.down.circle"
            }
        }
    }

    private var surface: Color { scheme == .dark ? Color(white: 0.185) : .white }
    private var canvas: Color { scheme == .dark ? Color(white: 0.125) : Color(white: 0.965) }
    private var hasBar: Bool { model.options.style == .standard || model.options.style == .minimal }

    private var manual: Bool { model.options.mode == .manual }

    private var colorHelp: String {
        if manual { return L("점이 겹치면 시스템 설정 → 데스크탑 및 Dock에서 기본 표시기를 끄세요.") }
        if model.options.perIconContrast {
            return L("각 아이콘 주변의 배경 밝기에 맞춰 자동 대비 색상을 따로 정합니다.")
        }
        return L("Dock 밝기에 맞춰 색상을 바꿉니다. 화면 기록 없이 쓰려면 수동 색상을 선택하세요.")
    }

    private func colorButton(_ target: IndicatorColorPanel.Target) -> some View {
        let rgb = target == .active ? model.options.activeColor : model.options.backgroundColor
        return Button {
            model.colors.show(target, model: model)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(Color(nsColor: rgb.color))
                    .overlay(Circle().strokeBorder(.primary.opacity(0.22)))
                    .frame(width: 16, height: 16)
                Text(L("색상 변경…")).font(.callout)
            }
            .padding(.horizontal, 3)
        }
        .accessibilityLabel(L("%@ 색상 변경", target.title))
        .accessibilityValue(String(format: "#%06X", rgb.hex))
        .help(L("%@ 색상 선택기 열기", target.title))
        .onDisappear { model.colors.close(ifEditing: target) }
    }

    private var activeSource: Binding<ActiveColorSource> {
        Binding(get: { model.options.effectiveSource }, set: { model.options.activeSource = $0 })
    }

    private var length: Binding<Double> {
        Binding(get: { model.options.length }, set: { model.options.barLength = $0 })
    }

    private var contrast: Binding<Double> {
        Binding(get: { Double(model.options.contrast) },
                set: { model.options.contrast = Int($0.rounded()) })
    }

    private var position: Binding<Double> {
        Binding(get: { model.options.inset(from: model.native) },
                set: { model.options.offset = ($0 * 2).rounded() / 2 - model.native })
    }

    private var navigation: some View {
        HStack(spacing: 0) {
            ForEach(Section.allCases, id: \.self) { item in
                let selected = item == section
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { section = item }
                } label: {
                    Label(L(item.rawValue), systemImage: item.symbol)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.accentColor : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if selected { Capsule().fill(Color.accentColor).frame(width: 76, height: 2.5) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 20)
        .background(surface)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 15)
            .background(surface, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.primary.opacity(0.07)))
    }

    private func styleChoice(_ style: IndicatorStyle) -> some View {
        let selected = model.options.style == style
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        // Keep the samples legible even when the actual opacity is set to zero.
        let sample = DotOptions(diameter: 9, mode: .manual, style: style,
                                activeColor: RGB(NSColor.controlAccentColor) ?? RGB(0x007AFF),
                                backgroundColor: RGB(scheme == .dark ? 0xFFFFFF : 0x586078), showBorder: false)
        return Button { model.options.style = style } label: {
            VStack(spacing: 7) {
                HStack(spacing: 7) {
                    ForEach([true, false], id: \.self) { active in
                        IndicatorSample(mark: Mark(active: active, edge: .bottom, ink: .black, options: sample))
                    }
                }
                .frame(height: 16)
                Text(style.title).font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.accentColor : .primary)
            }
            .frame(maxWidth: .infinity, minHeight: 65)
            .background(surface, in: shape)
            .overlay(shape.fill(Color.accentColor.opacity(selected ? 0.085 : hovered == style ? 0.045 : 0)))
            .overlay(shape.strokeBorder(selected ? Color.accentColor : .primary.opacity(hovered == style ? 0.2 : 0.08),
                                        lineWidth: selected ? 1.6 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { inside in hovered = inside ? style : (hovered == style ? nil : hovered) }
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var design: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L("인디케이터 스타일")).font(.headline)
                Spacer()
                Toggle(L("활성 앱 전환 애니메이션"), isOn: $model.options.animateFocus)
                    .toggleStyle(.switch).controlSize(.small)
                    .disabled(model.options.style != .standard || reduceMotion)
                    .help(reduceMotion ? L("macOS의 동작 줄이기가 켜져 있어 애니메이션을 표시하지 않습니다.")
                                       : L("기본 스타일에서 앱을 전환하면 점과 막대가 부드럽게 바뀝니다."))
                    .padding(.trailing, 8)
                Toggle(L("테두리"), isOn: $model.options.showBorder).toggleStyle(.switch).controlSize(.small)
            }
            .frame(height: 24)
            HStack(spacing: 8) {
                ForEach(IndicatorStyle.allCases, id: \.self) { styleChoice($0) }
            }
            .padding(.top, 10)
            HStack {
                Text(L("색상")).font(.headline)
                Spacer()
                Picker(L("색상 모드"), selection: $model.options.mode) {
                    Text(L("자동 대비")).tag(ColorMode.automatic)
                    Text(L("수동 색상")).tag(ColorMode.manual)
                }
                .labelsHidden().pickerStyle(.segmented)
                .help(L("수동 색상은 화면 기록 권한 없이 사용할 수 있습니다."))
            }
            .padding(.top, 20).padding(.bottom, 10)
            group {
                HStack {
                    Label(L("활성 앱"), systemImage: "macwindow.on.rectangle")
                    Spacer()
                    Picker(L("활성 앱 색상"), selection: activeSource) {
                        if !manual { Text(L("자동 대비")).tag(ActiveColorSource.automatic) }
                        Text(L("직접 선택")).tag(ActiveColorSource.custom)
                        Text(L("macOS 강조색")).tag(ActiveColorSource.accent)
                    }
                    .labelsHidden().fixedSize().pickerStyle(.menu)
                    if model.options.effectiveSource == .custom {
                        colorButton(.active)
                    }
                }.frame(height: 45)
                Divider()
                HStack {
                    if manual {
                        Label(L("백그라운드 앱"), systemImage: "square.stack.3d.up")
                        Spacer()
                        colorButton(.background)
                    } else {
                        Label(L("대비 기준"), systemImage: "circle.lefthalf.filled")
                        Spacer()
                        Picker(L("대비 기준"), selection: $model.options.perIconContrast) {
                            Text(L("Dock 전체")).tag(false)
                            Text(L("아이콘별")).tag(true)
                        }
                        .labelsHidden().pickerStyle(.segmented).fixedSize()
                    }
                }.frame(height: 45)
            }
            Label(colorHelp, systemImage: manual ? "info.circle" : "circle.lefthalf.filled")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .padding(.top, 11)
        }
    }

    private func adjustment(_ label: String, value: Binding<Double>, range: ClosedRange<Double>,
                            step: Double = 0.5, reset: (() -> Void)? = nil) -> some View {
        let snapped = Binding(get: { value.wrappedValue }, set: { value.wrappedValue = ($0 / step).rounded() * step })
        let text = String(format: step == 1 ? "%.0f%%" : "%.1f pt", value.wrappedValue)
        return HStack(spacing: 12) {
            HStack(spacing: 5) {
                Text(label)
                if let reset {
                    Button(action: reset) { Image(systemName: "arrow.counterclockwise.circle") }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .help(L("%@ 자동", label)).accessibilityLabel(L("%@ 자동", label))
                }
            }.frame(width: 100, alignment: .leading)
            Slider(value: snapped, in: range)
                .accessibilityLabel(label).accessibilityValue(text)
                .accessibilityAdjustableAction { direction in
                    let delta = direction == .increment ? step : -step
                    value.wrappedValue = min(range.upperBound, max(range.lowerBound, value.wrappedValue + delta))
                }
            HStack(spacing: 3) {
                adjustButton("minus", name: L("%@ 줄이기", label), disabled: value.wrappedValue <= range.lowerBound) {
                    value.wrappedValue = max(range.lowerBound, value.wrappedValue - step)
                }
                Text(text).monospacedDigit().font(.callout).frame(width: 50)
                adjustButton("plus", name: L("%@ 늘리기", label), disabled: value.wrappedValue >= range.upperBound) {
                    value.wrappedValue = min(range.upperBound, value.wrappedValue + step)
                }
            }
            .background(.primary.opacity(0.05), in: Capsule())
        }
        .frame(height: 49)
    }

    private func adjustButton(_ symbol: String, name: String, disabled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                .frame(width: 26, height: 26).contentShape(Circle())
        }.buttonStyle(.plain).buttonRepeatBehavior(.enabled)
            .disabled(disabled).help(name).accessibilityLabel(name)
    }

    private var adjustments: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("크기와 위치")).font(.headline)
            group {
                adjustment(L("점 크기"), value: $model.options.diameter, range: 3...10)
                if hasBar {
                    Divider()
                    adjustment(L("막대 길이"), value: length, range: model.options.lengthRange) {
                        model.options.barLength = 0
                    }
                }
                Divider()
                adjustment(L("점 위치"), value: position, range: model.options.insetRange) { model.options.offset = 0 }
            }
            if !hasBar {
                Text(L("막대 길이는 기본과 미니멀 스타일에서 조절할 수 있습니다."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            group {
                adjustment(manual ? L("불투명도") : L("색상 대비"), value: contrast, range: 0...100, step: 1)
                Divider()
                HStack {
                    let label = manual ? L("백그라운드 앱 불투명도 절반으로 줄이기") : L("백그라운드 앱 대비 절반으로 줄이기")
                    Text(label)
                    Spacer()
                    Toggle(label, isOn: $model.options.dimBackground)
                        .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }.frame(height: 44)
            }
        }
    }

    private var general: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("MacDockDots").font(.title3.bold())
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                        Text(L("버전 %@", version)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(L("MacDockDots 정보"), action: model.about)
            }
            group {
                HStack {
                    Label(L("언어"), systemImage: "globe")
                    Spacer()
                    LanguagePicker()
                }.frame(height: 42)
                Divider()
                HStack {
                    Label(L("로그인 시 자동 실행"), systemImage: "power")
                    Spacer()
                    if model.loginStatus == .requiresApproval {
                        Button(L("승인 필요…")) { SMAppService.openSystemSettingsLoginItems() }
                            .controlSize(.small)
                    }
                    Toggle(L("로그인 시 자동 실행"), isOn: Binding(
                        get: { model.loginStatus == .enabled || model.loginStatus == .requiresApproval },
                        set: { model.setLogin($0) }
                    )).toggleStyle(.switch).labelsHidden().controlSize(.small)
                }.frame(height: 42)
                Divider()
                actionRow(L("권한 확인"), symbol: "lock.shield", action: model.permissions)
                Divider()
                actionRow(L("재설치 및 제거"), symbol: "shippingbox", action: model.manage)
            }
            Text(manual ? L("수동 색상은 Dock 접근 권한만 사용합니다.") : L("자동 대비에는 Dock 접근과 화면 기록 권한이 필요합니다."))
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private func actionRow(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: symbol)
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
            .frame(height: 42).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Circle().fill(model.status.count != nil ? Color.green : .secondary).frame(width: 7, height: 7)
            Text(model.status.title).foregroundStyle(.secondary)
            Spacer()
            if section == .design || section == .adjustments {
                Button { confirmingReset = true } label: {
                    Label(L("기본값 복원"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .alert(L("디자인을 기본값으로 복원할까요?"), isPresented: $confirmingReset) {
                    Button(L("취소"), role: .cancel) {}
                    Button(L("복원")) {
                        model.colors.close()
                        model.options = DotOptions(mode: model.options.mode)
                    }
                } message: { Text(L("색상 모드와 로그인 설정은 유지됩니다.")) }
            }
        }
        .font(.callout)
        .frame(height: 44)
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsDock(options: model.options, native: model.native)
            navigation
            Group {
                switch section {
                case .design: design
                case .adjustments: adjustments
                case .general: general
                case .updates: UpdateSettings(updates: model.updates)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 296, maxHeight: 296, alignment: .topLeading)
            .padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 14)
            Divider()
            footer.padding(.horizontal, 24)
        }
        .frame(width: 580)
        .background(canvas)
    }
}

private struct UpdateSettings: View {
    @ObservedObject private var language = LanguageStore.shared
    @ObservedObject var updates: Updates

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("MacDockDots").font(.title3.bold())
                    Text(AppInfo.version).foregroundStyle(.secondary)
                }
                Spacer()
                ReleaseNotesButton()
                Button(updates.available.map { L("버전 %@ 보기…", $0) } ?? L("지금 확인…")) {
                    updates.check()
                }.buttonStyle(.borderedProminent).disabled(!updates.canCheck)
            }
            VStack(spacing: 0) {
                preference(L("자동으로 업데이트 확인"), detail: L("하루에 한 번 GitHub의 최신 정식 릴리스를 확인합니다."),
                           value: Binding(get: { updates.automatic }, set: updates.setAutomatic))
                Divider()
                preference(L("자동으로 다운로드 및 설치"), detail: L("새 버전을 미리 받아 앱을 종료할 때 설치합니다."),
                           value: Binding(get: { updates.install }, set: updates.setInstall))
                    .disabled(!updates.automatic)
            }
            .padding(.horizontal, 15)
            .background(.background, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.primary.opacity(0.08)))
            HStack {
                if let date = updates.lastCheck {
                    let lastCheck = date.formatted(.dateTime.year().month().day().hour().minute()
                        .locale(Locale(identifier: LanguageStore.shared.selection.rawValue)))
                    Text(L("마지막 확인 시도 · %@", lastCheck))
                } else {
                    Text(L("아직 업데이트를 확인하지 않았습니다."))
                }
                Spacer()
                Link(L("GitHub 릴리스 ↗"), destination: Updates.releases)
            }.font(.callout).foregroundStyle(.secondary)
            Text(L("업데이트 확인 시 GitHub에 연결합니다. 자동 확인을 꺼도 ‘지금 확인’은 사용할 수 있습니다."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func preference(_ title: String, detail: String, value: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(title, isOn: value).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }.frame(height: 62)
    }
}

struct MaintenanceView: View {
    @ObservedObject private var language = LanguageStore.shared
    let reinstall: () -> Void
    let repair: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(L("재설치 및 제거")).font(.title2.bold())
            Text(L("새 버전으로 교체")).font(.headline)
            Text(L("색상 모드와 스타일을 포함한 표시 설정을 백업합니다. 앱이 종료되면 Finder에서 같은 위치에 새 앱을 덮어쓰세요. 다음 실행 때 누락된 설정을 복원합니다."))
                .fixedSize(horizontal: false, vertical: true)
            Button(L("설정 유지하고 종료"), action: reinstall)
            Divider()
            Text(L("업데이트 후 권한이 인식되지 않을 때")).font(.headline)
            Text(L("허용되지 않은 권한을 선택해 이 앱의 등록만 초기화합니다. macOS에서 해당 권한을 다시 허용해야 합니다."))
                .fixedSize(horizontal: false, vertical: true)
            Button(L("권한 등록 복구…"), action: repair)
            Divider()
            Text(L("앱 제거")).font(.headline)
            Text(L("자동 실행을 해제하고 저장한 설정과 재설치 백업을 지웁니다. 종료 후 Finder에서 선택된 앱을 휴지통으로 옮기세요. 남은 권한은 시스템 설정에서 해제할 수 있습니다."))
                .fixedSize(horizontal: false, vertical: true)
            Button(L("설정 초기화 후 종료…"), role: .destructive, action: remove)
        }
        .padding(22)
        .frame(width: 428, alignment: .leading)
    }
}
