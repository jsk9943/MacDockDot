import SwiftUI

enum AppLanguage: String, CaseIterable {
    case korean = "ko", english = "en"
    var name: String { self == .korean ? "한국어" : "English" }

    private static let englishBundle = Bundle.main.url(forResource: "en", withExtension: "lproj")
        .flatMap(Bundle.init(url:))

    func text(_ key: String) -> String {
        guard self == .english else { return key }
        return Self.englishBundle?.localizedString(forKey: key, value: key, table: nil) ?? key
    }
}

// App language is independent of macOS and of the indicator design preset.
final class LanguageStore: ObservableObject {
    static let shared = LanguageStore()
    static let key = "appLanguage"
    private let preferences: UserDefaults
    var onChange: () -> Void = {}

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        selection = preferences.string(forKey: Self.key).flatMap(AppLanguage.init) ?? .korean
    }

    @Published var selection: AppLanguage {
        didSet {
            guard oldValue != selection else { return }
            preferences.set(selection.rawValue, forKey: Self.key)
            onChange()
        }
    }
}

// Korean source text doubles as the fallback if a translation is missing.
func L(_ key: String, _ arguments: String...) -> String {
    let text = LanguageStore.shared.selection.text(key)
    return arguments.isEmpty ? text : String(format: text, arguments: arguments)
}

struct LanguagePicker: View {
    @ObservedObject private var language = LanguageStore.shared

    var body: some View {
        Picker(L("언어"), selection: $language.selection) {
            ForEach(AppLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        .labelsHidden().pickerStyle(.segmented).fixedSize()
    }
}
