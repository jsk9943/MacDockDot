import SwiftUI

@MainActor
enum AppInfo {
    static var version: String {
        let info = Bundle.main.infoDictionary
        return L("버전 %@ (빌드 %@)", info?["CFBundleShortVersionString"] as? String ?? "–",
                 info?["CFBundleVersion"] as? String ?? "–")
    }

    static let repository = Updates.releases.deletingLastPathComponent()
}

struct AboutView: View {
    @ObservedObject private var language = LanguageStore.shared
    @ObservedObject var updates: Updates
    @ViewState private var document: Document?

    enum Document: String, Identifiable {
        case privacy, licenses
        var id: String { rawValue }
        var title: String { self == .privacy ? L("개인정보 처리방침") : L("오픈소스 라이선스") }
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 94, height: 94)
                .accessibilityHidden(true)
            Text("MacDockDots").font(.system(size: 23, weight: .bold)).padding(.top, 6)
            Text(AppInfo.version).foregroundStyle(.secondary).textSelection(.enabled).padding(.top, 4)
            Text(L("개발자 %@", "jsk9943")).font(.callout).foregroundStyle(.secondary).padding(.top, 5)
            HStack(spacing: 10) {
                ReleaseNotesButton()
                Button(updates.available.map { L("버전 %@ 보기…", $0) } ?? L("업데이트 확인…")) {
                    updates.check()
                }.buttonStyle(.borderedProminent).disabled(!updates.canCheck)
            }
            .padding(.vertical, 19)
            HStack(spacing: 22) {
                Link(destination: AppInfo.repository) { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
                Link(destination: AppInfo.repository.appendingPathComponent("issues")) {
                    Label(L("버그 제보"), systemImage: "ladybug")
                }
            }
            Divider().padding(.vertical, 16)
            HStack(spacing: 20) {
                Button(Document.privacy.title) { document = .privacy }
                Button(Document.licenses.title) { document = .licenses }
            }
            .font(.callout).buttonStyle(.link)
        }
        .padding(24).frame(width: 370).background(.background)
        .sheet(item: $document) { item in
            AboutDocument(document: item)
        }
    }
}

struct AboutDocument: View {
    let document: AboutView.Document
    @ObservedObject private var language = LanguageStore.shared
    @Environment(\.dismiss) private var dismiss

    private func read(_ file: String) -> String {
        guard let url = Bundle.main.url(forResource: file, withExtension: nil),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return L("문서를 열 수 없습니다.")
        }
        return text
    }

    private func license(_ file: String) -> String {
        read(file).components(separatedBy: "\n\n")
            .map { $0.replacingOccurrences(of: "\n", with: " ") }
            .joined(separator: "\n\n")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(document.title).font(.title3.bold())
                Spacer()
                Button(L("완료")) { dismiss() }.keyboardShortcut(.defaultAction)
            }.padding(18)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if document == .licenses {
                        Text("MacDockDots").font(.headline)
                        Text(verbatim: license("LICENSE"))
                        Divider()
                        Text("Sparkle").font(.headline)
                        Text(verbatim: license("Sparkle-LICENSE"))
                    } else {
                        let file = language.selection == .english ? "PRIVACY.en.md" : "PRIVACY.md"
                        let paragraphs = read(file).components(separatedBy: "\n\n")
                        ForEach(paragraphs.indices, id: \.self) { index in
                            let paragraph = paragraphs[index]
                            if paragraph.hasPrefix("#") {
                                Text(paragraph.drop(while: { $0 == "#" || $0 == " " })).font(.headline)
                            } else {
                                Text((try? AttributedString(markdown: paragraph,
                                    options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                                    ?? AttributedString(paragraph))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled).padding(20)
            }
        }.frame(width: 520, height: 460)
    }
}
