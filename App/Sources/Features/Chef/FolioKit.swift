import SwiftUI

// Small v2 building blocks shared by the Chef, Planner, Profile, Knowledge, Dish analysis,
// Household and Reminders screens (docs/design/SYSTEM.md §5). They only compose `Design/*`
// tokens and components; once `Views/Components.swift` gains the shared `BottomActionBar`,
// `EmptyBlock` and `NYTextFieldStyle`, these can be folded into them.

/// A selectable word (SYSTEM.md §v3): rendered as a `SelectableChip` (accent fill + check when
/// on). Hugs its title, 44pt hit area, `.isSelected` trait; dimmed when disabled.
struct FolioWord: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        SelectableChip(title: title, isSelected: isSelected, action: action)
            .fixedSize()
            .opacity(isEnabled ? 1 : Self.disabledOpacity)
            .sensoryFeedback(.selection, trigger: isSelected)
    }

    private static let disabledOpacity: Double = 0.45
}

/// Toggle row on paper: `body` title, optional `footnote` detail, cobalt switch, min height 56.
struct FolioToggleRow: View {
    let title: String
    var detail: String? = nil
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(verbatim: title)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(verbatim: detail)
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Color.cobalt)
        .padding(.vertical, Space.s2)
        .frame(minHeight: Theme.minRowHeight)
    }
}

/// Label of a ruled link row: title left, optional value, small chevron (`inkSoft`), no icon.
struct FolioLinkLabel: View {
    let title: String
    var value: String? = nil

    init(_ title: String, value: String? = nil) {
        self.title = title
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: title)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s2)
            if let value {
                Text(verbatim: value)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .contentShape(Rectangle())
    }
}

/// Bottom action bar (SYSTEM.md §5.17): top hairline, `paper` (or `raised` in sheets)
/// background, screen-margin padding. Put one Primary in it.
struct FolioBottomBar<Content: View>: View {
    var background: Color = .paper
    private let content: Content

    init(background: Color = .paper, @ViewBuilder content: () -> Content) {
        self.background = background
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.hair)
            VStack(alignment: .leading, spacing: Space.s2) {
                content
            }
            .padding(.vertical, Space.s3)
            .screenMargin()
        }
        .background(background.ignoresSafeArea())
    }
}

/// Empty / error / offline block (SYSTEM.md §5.14 EmptyBlock): placeholder plate ring, optional
/// kicker, `title1` headline, `reading` message, optional Secondary action. Left-aligned.
struct FolioEmptyBlock: View {
    let title: String
    let message: String
    var kicker: String? = nil
    var kickerColor: Color = .inkSoft
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    /// Ingredients of the still life above the title (v3).
    var still: [String] = EmptyStill.recipes

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            EmptyStill(still)
            if let kicker {
                Kicker(kicker, color: kickerColor)
            }
            Text(verbatim: title)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, Space.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s6)
    }
}

/// Inline AI/service error (SYSTEM.md §5.19): `accent` kicker "BİR SORUN OLUŞTU", message in
/// `body` ink, optional diagnostic code. The caller adds the retry / paywall buttons below.
struct FolioErrorLine: View {
    let message: String
    var code: String? = nil

    /// v3: a card with a tomato rule on the leading edge.
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Kicker(String(appLocalized: "Bir sorun oluştu"), color: .accent)
            Text(verbatim: message)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let code {
                Text(verbatim: "Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.s4)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Color.accent.opacity(0.08))
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: Rule.heavyWidth, style: .continuous)
                .fill(Color.accent)
                .frame(width: Rule.heavyWidth * 2)
                .padding(.vertical, Space.s3)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Text field surface (SYSTEM.md §5.13): `raised` fill (`paper` inside sheets), 1pt
    /// `ruleStrong` border (2pt `cobalt` while focused), `Radius.control`, min height 48.
    func folioField(isFocused: Bool = false, fill: Color = .raised) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        return self
            .padding(.horizontal, Space.s4)
            .padding(.vertical, Space.s3)
            .frame(minHeight: 48)
            .background(fill, in: shape)
            .overlay(
                shape.strokeBorder(isFocused ? Color.cobalt : Color.ruleStrong, lineWidth: isFocused ? 2 : 1)
            )
    }
}
