import SwiftUI

/// v3 selectable chip (allergies, diets, filters): `raised` with a `rule` border when off, filled
/// with the accent and a check when on (word + mark, never colour alone). `fill` stretches it to
/// its column (grids); otherwise it hugs the title (flow layouts).
struct SelectableChip: View {
    let title: String
    let isSelected: Bool
    var fill: Bool = false
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Explicit: the private environment value would make the memberwise init file-private.
    init(title: String, isSelected: Bool, fill: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.fill = fill
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s1) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                }
                Text(verbatim: title)
                    .typeStyle(.callout)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if fill { Spacer(minLength: 0) }
            }
            .foregroundStyle(isSelected ? Color.onAccent : Color.ink)
            .padding(.horizontal, Space.s3)
            .padding(.vertical, Space.s2)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: Theme.minHit, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(isSelected ? Color.accent : Color.raised)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : Color.rule, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        }
        // Several chips can share one list row: a custom style keeps taps on the tapped chip.
        .buttonStyle(PressableRowStyle())
        .animation(Motion.state.animation(reduceMotion: reduceMotion), value: isSelected)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
