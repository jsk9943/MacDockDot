import SwiftUI

struct ReleaseNote: Decodable, Identifiable {
    struct Content: Decodable {
        let title: String
        let changes: [String]
    }

    let version: String
    let ko: Content
    let en: Content
    var id: String { version }

    // Load once, only when the user opens the history.
    static let history: [ReleaseNote] = {
        guard let url = Bundle.main.url(forResource: "ReleaseNotes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([ReleaseNote].self, from: data)) ?? []
    }()
}

struct ReleaseNotesButton: View {
    @ObservedObject private var language = LanguageStore.shared
    @ViewState private var presented = false

    var body: some View {
        Button(language.selection.text("업데이트 내역")) { presented = true }
            .sheet(isPresented: $presented) { ReleaseNotesView() }
    }
}

struct ReleaseNotesView: View {
    @ObservedObject private var language = LanguageStore.shared
    @Environment(\.dismiss) private var dismiss
    private let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("업데이트 내역")).font(.title3.bold())
                Spacer()
                Button(L("완료")) { dismiss() }.keyboardShortcut(.defaultAction)
            }.padding(18)
            Divider()
            if ReleaseNote.history.isEmpty {
                ContentUnavailableView(L("문서를 열 수 없습니다."), systemImage: "doc")
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(ReleaseNote.history) { note in
                            let isCurrent = note.version == current
                            ReleaseRow(version: note.version, isCurrent: isCurrent,
                                       content: language.selection == .english ? note.en : note.ko,
                                       expanded: isCurrent)
                            if note.id != ReleaseNote.history.last?.id { Divider() }
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 6)
                }
            }
        }
        .frame(width: 540, height: 480)
    }
}

private struct ReleaseRow: View {
    let version: String
    let isCurrent: Bool
    let content: ReleaseNote.Content
    @ViewState var expanded: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(content.changes.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(.secondary).accessibilityHidden(true)
                        Text(verbatim: content.changes[index]).textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8).padding(.bottom, 4)
        } label: {
            HStack(spacing: 10) {
                Text(verbatim: version).monospacedDigit().bold()
                Text(verbatim: content.title).fontWeight(.medium)
                Spacer()
                if isCurrent {
                    Text(L("현재 버전")).font(.caption.bold()).foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { expanded.toggle() }
        }
        .padding(.vertical, 13)
    }
}
