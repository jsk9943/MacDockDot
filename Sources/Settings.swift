import SwiftUI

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
        let strength = model.options.strength(background: background)
        let base = dark ? 0.15 : 0.9
        let level = base + ((dark ? 1.0 : 0.0) - base) * strength
        return VStack(spacing: 0) {
            Image(systemName: background ? "folder.fill" : "safari.fill")
                .font(.system(size: 27))
                .foregroundStyle(background ? Color.cyan : Color.blue)
                .frame(height: 34)
            Circle().fill(Color(white: level)).frame(width: 6, height: 6)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Dock 인디케이터").font(.title2.bold())
                Spacer()
                Text(model.status).foregroundStyle(.secondary).font(.callout)
            }
            HStack(spacing: 12) { preview(dark: true); preview(dark: false) }
            VStack(spacing: 6) {
                HStack {
                    Text("색상 대비").font(.headline)
                    Spacer()
                    Text("\(model.options.contrast)%").monospacedDigit().bold()
                    Stepper("대비 1% 조절", value: contrast, in: 0...100, step: 1).labelsHidden()
                }
                Slider(value: contrast, in: 0...100, step: 1).accessibilityLabel("색상 대비")
                HStack { Text("배경색"); Spacer(); Text("검정 · 흰색") }.font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(spacing: 6) {
                HStack {
                    Text("점 위치").font(.headline)
                    Button("자동") { model.options.offset = 0 }.controlSize(.small)
                    Spacer()
                    Text(String(format: "%.1f pt", position.wrappedValue)).monospacedDigit().bold()
                    Stepper("위치 0.5포인트 조절", value: position, in: 3.5...18.5, step: 0.5).labelsHidden()
                }
                Slider(value: position, in: 3.5...18.5, step: 0.5).accessibilityLabel("화면 가장자리에서 점까지의 거리")
                HStack { Text("Dock 바깥쪽"); Spacer(); Text("앱 아이콘 쪽") }.font(.caption).foregroundStyle(.secondary)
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
                Button("기본값 복원") { model.options = DotOptions() }
                Spacer()
                Text("변경 사항은 바로 저장됩니다.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(width: 428)
    }
}
