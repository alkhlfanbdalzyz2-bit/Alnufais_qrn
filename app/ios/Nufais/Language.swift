import SwiftUI

/// لغة الواجهة. نص القرآن والأذكار يبقى عربيًا في اللغتين.
enum Language: String {
    case ar, en

    private(set) static var current = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .ar
    /// ترجمة أسماء السور والأقسام، تأتي مع ملف المحتوى.
    static var words: [String: String] = [:]

    var other: Language { self == .ar ? .en : .ar }
    var direction: LayoutDirection { self == .ar ? .rightToLeft : .leftToRight }
    var locale: Locale { Locale(identifier: rawValue) }

    @MainActor
    static func use(_ language: Language) {
        current = language
        UserDefaults.standard.set(language.rawValue, forKey: "language")
        applyToUIKit()
        Reminders.shared.languageChanged()
    }

    /// ما يرسمه النظام خارج شاشات التطبيق (الشريط العلوي والتبويبات).
    @MainActor
    static func applyToUIKit() { UIView.appearance().semanticContentAttribute = current == .ar ? .forceRightToLeft : .forceLeftToRight }
}

func L(_ arabic: String, _ english: String) -> String { Language.current == .ar ? arabic : english }

extension String {
    /// اسم من ملف المحتوى باللغة الحالية، ويبقى عربيًا إن لم تكن له ترجمة.
    var tr: String { Language.current == .ar ? self : Language.words[self] ?? self }
}

struct LanguageButton: View {
    @AppStorage("language") private var language = Language.ar.rawValue
    var body: some View {
        Button { Language.use(Language.current.other) } label: {
            Label(Language.current == .ar ? "English" : "العربية", systemImage: "globe").font(.medium(14, .subheadline))
        }
    }
}
