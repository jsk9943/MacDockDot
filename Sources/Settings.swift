import SwiftUI
import ServiceManagement

// Select the property wrapper on Command Line Tools SDKs that lack SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

@MainActor
final class SettingsModel: ObservableObject {
    private let preferences: UserDefaults
    let colors = IndicatorColorPanel()
    let updates = Updates()

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        options = DotOptions.load(from: preferences)
    }

    @Published var options: DotOptions {
        didSet {
            guard options != oldValue else { return }
            options.save(to: preferences)
            changed(oldValue)
        }
    }
    @Published var native: Double = 8
    @Published var status = "준비 중…"
    var changed: (DotOptions) -> Void = { _ in }
    var permissions: () -> Void = {}
    var manage: () -> Void = {}
    var setLogin: (Bool) -> Void = { _ in }
    @Published var loginStatus = LoginItem.main.status()

    func refreshLogin() {
        let status = LoginItem.main.status()
        if status != loginStatus { loginStatus = status }
    }
}

struct SettingsView: View {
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

    private func colorButton(_ target: IndicatorColorPanel.Target) -> some View {
        let rgb = target == .active ? model.options.activeColor : model.options.backgroundColor
        return Button {
            model.colors.show(target, model: model)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(Color(nsColor: rgb.color))
                    .overlay(Circle().strokeBorder(.primary.opacity(0.22)))
                    .frame(width: 16, height: 16)
                Text("색상 변경…").font(.callout)
            }
            .padding(.horizontal, 3)
        }
        .accessibilityLabel(target.rawValue + " 색상 변경")
        .accessibilityValue(String(format: "#%06X", rgb.hex))
        .help(target.rawValue + " 색상 선택기 열기")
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
                    Label(item.rawValue, systemImage: item.symbol)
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
                Text("인디케이터 스타일").font(.headline)
                Spacer()
                Toggle("테두리", isOn: $model.options.showBorder).toggleStyle(.switch).controlSize(.small)
            }
            .frame(height: 24)
            HStack(spacing: 8) {
                ForEach(IndicatorStyle.allCases, id: \.self) { styleChoice($0) }
            }
            .padding(.top, 10)
            HStack {
                Text("색상").font(.headline)
                Spacer()
                Picker("색상 모드", selection: $model.options.mode) {
                    Text("자동 대비").tag(ColorMode.automatic)
                    Text("수동 색상").tag(ColorMode.manual)
                }
                .labelsHidden().pickerStyle(.segmented)
                .help("수동 색상은 화면 기록 권한 없이 사용할 수 있습니다.")
            }
            .padding(.top, 20).padding(.bottom, 10)
            group {
                HStack {
                    Label("활성 앱", systemImage: "macwindow.on.rectangle")
                    Spacer()
                    Picker("활성 앱 색상", selection: activeSource) {
                        if !manual { Text("자동 대비").tag(ActiveColorSource.automatic) }
                        Text("직접 선택").tag(ActiveColorSource.custom)
                        Text("macOS 강조색").tag(ActiveColorSource.accent)
                    }
                    .labelsHidden().fixedSize().pickerStyle(.menu)
                    if model.options.effectiveSource == .custom {
                        colorButton(.active)
                    }
                }.frame(height: 45)
                Divider()
                HStack {
                    Label("백그라운드 앱", systemImage: "square.stack.3d.up")
                    Spacer()
                    if manual {
                        colorButton(.background)
                    } else {
                        Text("자동 대비").foregroundStyle(.secondary)
                    }
                }.frame(height: 45)
            }
            Label(manual ? "점이 겹치면 시스템 설정 → 데스크탑 및 Dock에서 기본 표시기를 끄세요."
                         : "Dock 밝기에 맞춰 색상을 바꿉니다. 화면 기록 없이 쓰려면 수동 색상을 선택하세요.",
                  systemImage: manual ? "info.circle" : "circle.lefthalf.filled")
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
                        .help("\(label) 자동").accessibilityLabel("\(label) 자동")
                }
            }.frame(width: 82, alignment: .leading)
            Slider(value: snapped, in: range)
                .accessibilityLabel(label).accessibilityValue(text)
                .accessibilityAdjustableAction { direction in
                    let delta = direction == .increment ? step : -step
                    value.wrappedValue = min(range.upperBound, max(range.lowerBound, value.wrappedValue + delta))
                }
            HStack(spacing: 3) {
                adjustButton("minus", name: label + " 줄이기", disabled: value.wrappedValue <= range.lowerBound) {
                    value.wrappedValue = max(range.lowerBound, value.wrappedValue - step)
                }
                Text(text).monospacedDigit().font(.callout).frame(width: 50)
                adjustButton("plus", name: label + " 늘리기", disabled: value.wrappedValue >= range.upperBound) {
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
            Text("크기와 위치").font(.headline)
            group {
                adjustment("점 크기", value: $model.options.diameter, range: 3...10)
                if hasBar {
                    Divider()
                    adjustment("막대 길이", value: length, range: model.options.lengthRange) {
                        model.options.barLength = 0
                    }
                }
                Divider()
                adjustment("점 위치", value: position, range: model.options.insetRange) { model.options.offset = 0 }
            }
            if !hasBar {
                Text("막대 길이는 기본과 미니멀 스타일에서 조절할 수 있습니다.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            group {
                adjustment(manual ? "불투명도" : "색상 대비", value: contrast, range: 0...100, step: 1)
                Divider()
                HStack {
                    let label = manual ? "백그라운드 앱 불투명도 절반으로 줄이기" : "백그라운드 앱 대비 절반으로 줄이기"
                    Text(label)
                    Spacer()
                    Toggle(label, isOn: $model.options.dimBackground)
                        .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }.frame(height: 44)
            }
        }
    }

    private var general: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("MacDockDots").font(.title3.bold())
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                        Text("버전 " + version).foregroundStyle(.secondary)
                    }
                }
            }
            group {
                HStack {
                    Label("로그인 시 자동 실행", systemImage: "power")
                    Spacer()
                    if model.loginStatus == .requiresApproval {
                        Button("승인 필요…") { SMAppService.openSystemSettingsLoginItems() }
                            .controlSize(.small)
                    }
                    Toggle("로그인 시 자동 실행", isOn: Binding(
                        get: { model.loginStatus == .enabled || model.loginStatus == .requiresApproval },
                        set: { model.setLogin($0) }
                    )).toggleStyle(.switch).labelsHidden().controlSize(.small)
                }.frame(height: 50)
                Divider()
                actionRow("권한 확인", symbol: "lock.shield", action: model.permissions)
                Divider()
                actionRow("재설치 및 제거", symbol: "shippingbox", action: model.manage)
            }
            Text(manual ? "수동 색상은 Dock 접근 권한만 사용합니다." : "자동 대비에는 Dock 접근과 화면 기록 권한이 필요합니다.")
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
            .frame(height: 50).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Circle().fill(model.status.contains("적용 중") ? Color.green : .secondary).frame(width: 7, height: 7)
            Text(model.status).foregroundStyle(.secondary)
            Spacer()
            if section == .design || section == .adjustments {
                Button { confirmingReset = true } label: {
                    Label("기본값 복원", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .alert("디자인을 기본값으로 복원할까요?", isPresented: $confirmingReset) {
                    Button("취소", role: .cancel) {}
                    Button("복원") {
                        model.colors.close()
                        model.options = DotOptions(mode: model.options.mode)
                    }
                } message: { Text("색상 모드와 로그인 설정은 유지됩니다.") }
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
    @ObservedObject var updates: Updates

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("MacDockDots").font(.title3.bold())
                    let info = Bundle.main.infoDictionary
                    let version = info?["CFBundleShortVersionString"] as? String ?? "–"
                    let build = info?["CFBundleVersion"] as? String ?? "–"
                    Text("버전 \(version) (빌드 \(build))").foregroundStyle(.secondary)
                }
                Spacer()
                Button(updates.available.map { "버전 \($0) 보기…" } ?? "지금 확인…") {
                    updates.check()
                }.buttonStyle(.borderedProminent).disabled(!updates.canCheck)
            }
            VStack(spacing: 0) {
                preference("자동으로 업데이트 확인", detail: "하루에 한 번 GitHub의 최신 정식 릴리스를 확인합니다.",
                           value: Binding(get: { updates.automatic }, set: updates.setAutomatic))
                Divider()
                preference("자동으로 다운로드 및 설치", detail: "새 버전을 미리 받아 앱을 종료할 때 설치합니다.",
                           value: Binding(get: { updates.install }, set: updates.setInstall))
                    .disabled(!updates.automatic)
            }
            .padding(.horizontal, 15)
            .background(.background, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.primary.opacity(0.08)))
            HStack {
                if let date = updates.lastCheck {
                    Text("마지막 확인 시도 · " + date.formatted(date: .abbreviated, time: .shortened))
                } else {
                    Text("아직 업데이트를 확인하지 않았습니다.")
                }
                Spacer()
                Link("GitHub 릴리스 ↗", destination: Updates.releases)
            }.font(.callout).foregroundStyle(.secondary)
            Text("업데이트 확인 시 GitHub에 연결합니다. 자동 확인을 꺼도 ‘지금 확인’은 사용할 수 있습니다.")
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
    let reinstall: () -> Void
    let repair: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("재설치 및 제거").font(.title2.bold())
            Text("새 버전으로 교체").font(.headline)
            Text("색상 모드와 스타일을 포함한 표시 설정을 백업합니다. 앱이 종료되면 Finder에서 같은 위치에 새 앱을 덮어쓰세요. 다음 실행 때 누락된 설정을 복원합니다.")
                .fixedSize(horizontal: false, vertical: true)
            Button("설정 유지하고 종료", action: reinstall)
            Divider()
            Text("업데이트 후 권한이 인식되지 않을 때").font(.headline)
            Text("허용되지 않은 권한을 선택해 이 앱의 등록만 초기화합니다. macOS에서 해당 권한을 다시 허용해야 합니다.")
                .fixedSize(horizontal: false, vertical: true)
            Button("권한 등록 복구…", action: repair)
            Divider()
            Text("앱 제거").font(.headline)
            Text("자동 실행을 해제하고 저장한 설정과 재설치 백업을 지웁니다. 종료 후 Finder에서 선택된 앱을 휴지통으로 옮기세요. 남은 권한은 시스템 설정에서 해제할 수 있습니다.")
                .fixedSize(horizontal: false, vertical: true)
            Button("설정 초기화 후 종료…", role: .destructive, action: remove)
        }
        .padding(22)
        .frame(width: 428, alignment: .leading)
    }
}
