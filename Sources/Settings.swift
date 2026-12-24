import SwiftUI
import ServiceManagement

@MainActor
final class SettingsModel: ObservableObject {
    @Published var options = DotOptions.load() {
        didSet {
            guard options != oldValue else { return }
            options.save()
            changed()
        }
    }
    @Published var native: Double = 8
    @Published var status = "준비 중…"
    var changed: () -> Void = {}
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

    private var contrast: Binding<Double> {
        Binding(get: { Double(model.options.contrast) },
                set: { model.options.contrast = Int($0.rounded()) })
    }

    private var position: Binding<Double> {
        Binding(get: { model.options.inset(from: model.native) },
                set: { model.options.offset = ($0 * 2).rounded() / 2 - model.native })
    }

    private func sample(dark: Bool, background: Bool) -> some View {
        let style = Mark(active: !background, edge: .bottom, ink: dark ? .white : .black, options: model.options)
        return VStack(spacing: 0) {
            Image(systemName: background ? "folder.fill" : "safari.fill")
                .font(.system(size: 27))
                .foregroundStyle(background ? Color.cyan : Color.blue)
                .frame(height: 34)
            Capsule().fill(Color(white: style.gray))
                .overlay(Capsule().strokeBorder(Color(white: style.border).opacity(0.8), lineWidth: 0.5))
                .frame(width: style.size.width, height: style.size.height)
                .opacity(style.opacity)
                .offset(y: 11 - position.wrappedValue)
                .frame(height: 22)
        }
    }

    private func preview(dark: Bool) -> some View {
        HStack(spacing: 28) {
            sample(dark: dark, background: false)
            sample(dark: dark, background: true)
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity)
        .background(Color(white: dark ? 0.15 : 0.9), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.primary.opacity(0.08)))
        .accessibilityHidden(true)
    }

    private func adjustment(_ label: String, value: Binding<Double>, range: ClosedRange<Double>,
                            step: Double, format: String) -> some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 56, alignment: .leading)
            Slider(value: value, in: range, step: step)
                .accessibilityLabel(label)
            Text(String(format: format, value.wrappedValue)).monospacedDigit()
                .frame(width: 56, alignment: .trailing)
            Stepper(label, value: value, in: range, step: step).labelsHidden()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Dock 인디케이터").font(.title2.bold())
                Spacer()
                Text(model.status).foregroundStyle(.secondary).font(.callout)
            }
            HStack(spacing: 12) { preview(dark: true); preview(dark: false) }
            Text("활성 앱은 짧은 막대, 나머지 실행 앱은 점으로 표시합니다.")
                .foregroundStyle(.secondary).font(.callout)
            adjustment("색상 대비", value: contrast, range: 0...100, step: 1, format: "%.0f%%")
            adjustment("점 크기", value: $model.options.diameter, range: 3...10, step: 0.5, format: "%.1f pt")
            adjustment("점 위치", value: position, range: model.options.insetRange, step: 0.5, format: "%.1f pt")
            HStack {
                Button("위치 자동") { model.options.offset = 0 }.controlSize(.small)
                Text("오른쪽으로 옮기면 아이콘에 가까워집니다.").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("백그라운드 앱 대비 절반으로 줄이기").font(.headline)
                    Text(String(format: "활성 앱 %d%%   ·   백그라운드 앱 %g%%", model.options.contrast,
                                100 * model.options.strength(background: true)))
                        .font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Toggle("백그라운드 앱 대비 절반으로 줄이기", isOn: $model.options.dimBackground)
                    .toggleStyle(.switch).labelsHidden()
            }
            HStack {
                Text("로그인 시 자동 실행").font(.headline)
                Spacer()
                if model.loginStatus == .requiresApproval {
                    Button("승인 필요…") { SMAppService.openSystemSettingsLoginItems() }
                        .controlSize(.small)
                }
                Toggle("로그인 시 자동 실행", isOn: Binding(
                    get: { model.loginStatus == .enabled || model.loginStatus == .requiresApproval },
                    set: { model.setLogin($0) }
                )).toggleStyle(.switch).labelsHidden()
            }
            Divider()
            HStack {
                Button("기본값 복원") { model.options = DotOptions() }
                Spacer()
                Button("재설치 및 제거…") { model.manage() }
            }
        }
        .padding(22)
        .frame(width: 428)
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
            Text("점의 크기, 위치, 대비와 백그라운드 옵션을 백업합니다. 앱이 종료되면 Finder에서 같은 위치에 새 앱을 덮어쓰세요. 다음 실행 때 누락된 설정을 복원합니다.")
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
