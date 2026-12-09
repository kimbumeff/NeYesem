import SwiftUI

/// One selectable word of a `FilterWordBar` (docs/design/SYSTEM.md §5.9).
struct FilterWord: Identifiable {
    /// Also the `accessibilityIdentifier` for UI tests (e.g. `filter_category_kahvalti`).
    let id: String
    /// Already-localized title.
    let title: String
    let isSelected: Bool
    let action: () -> Void
}

/// A boxless word button: `inkSoft` when off, `ink` + 2pt `ink` underline when on.
/// 44pt tall hit area, `.isSelected` for VoiceOver. No capsule, no fill, no emoji.
struct FilterWordButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .typeStyle(.button)
                .foregroundStyle(isSelected ? Color.ink : Color.inkSoft)
                .lineLimit(1)
                .padding(.bottom, Space.s1)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.ink)
                        .frame(height: Rule.heavyWidth)
                        .opacity(isSelected ? 1 : 0)
                }
                .frame(minHeight: Theme.minHit)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .animation(Motion.state.animation(reduceMotion: reduceMotion), value: isSelected)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

/// Row of filter words. Scrolls horizontally (screen-margin insets) or, with `wraps`, flows onto
/// several lines (filter sheet, accessibility text sizes).
struct FilterWordBar: View {
    let words: [FilterWord]
    /// Optional leading label word ("Yöre"), `inkSoft` meta.
    var label: String? = nil
    var wraps = false
    /// v3 filter sheet: words as `SelectableChip`s; the Tarifler category tabs keep the underline.
    var chips = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if wraps || dynamicTypeSize.isAccessibilitySize {
            DiscoveryFlowLayout(spacing: chips ? Space.s2 : Space.s5, lineSpacing: chips ? Space.s2 : 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Filtreler"))
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s5) {
                    content
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Filtreler"))
        }
    }

    @ViewBuilder
    private var content: some View {
        if let label {
            Text(verbatim: label)
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .frame(minHeight: Theme.minHit)
                .accessibilityHidden(true)
        }
        ForEach(words) { word in
            if chips {
                SelectableChip(title: word.title, isSelected: word.isSelected, action: word.action)
                    .fixedSize()
                    .sensoryFeedback(.selection, trigger: word.isSelected)
                    .accessibilityIdentifier(word.id)
            } else {
                FilterWordButton(title: word.title, isSelected: word.isSelected, action: word.action)
                    .accessibilityIdentifier(word.id)
            }
        }
    }
}
