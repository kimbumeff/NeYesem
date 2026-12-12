import NeYesemCore
import SwiftUI

/// "Türkçe | English" choice. Each name is written in its own language so it can be read
/// whichever language the app is in. Switching applies at once (`LanguageSettings`).
struct LanguagePicker: View {
    @Environment(LanguageSettings.self) private var language

    var body: some View {
        HStack(spacing: Space.s2) {
            ForEach(ContentLanguage.allCases, id: \.self) { option in
                SelectableChip(
                    title: Self.name(of: option),
                    isSelected: language.language == option,
                    fill: true
                ) {
                    language.select(option)
                }
                .accessibilityIdentifier("language_\(option.rawValue)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: "Dil / Language"))
    }

    static func name(of option: ContentLanguage) -> String {
        switch option {
        case .tr: return "Türkçe"
        case .en: return "English"
        }
    }
}
