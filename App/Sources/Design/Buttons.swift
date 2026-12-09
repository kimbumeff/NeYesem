import SwiftUI

// Button styles (docs/design/SYSTEM.md §5.1, §v3). Filled buttons shrink to `pressedScale` while
// pressed (fill change only under Reduce Motion). One Primary (tomato fill) per screen.

/// Minimum heights from SYSTEM.md §5.1.
private enum ButtonMetrics {
    static let filledHeight: CGFloat = 54
    static let borderWidth: CGFloat = 1
    static let pressedScale: CGFloat = 0.96
}

/// Primary action: `accent` fill, `onAccent` label, `Radius.control`, full width, min height 52.
struct PrimaryButtonStyle: ButtonStyle {
    /// v1 colour parameter, kept for source compatibility. v2 primaries are always coral; passing
    /// `.inkSoft` (the v1 "not ready" look) draws the disabled state. Prefer `.disabled(_:)`.
    var color: Color = .accent
    /// Replaces the label with a spinner, keeping the width; the button stays visible.
    var isLoading: Bool = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let enabled = isEnabled && color != Color.inkSoft
        let fill: Color = !enabled ? .ruleStrong : (configuration.isPressed ? .accentPressed : .accent)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        return configuration.label
            .typeStyle(.button)
            .foregroundStyle(enabled ? Color.onAccent : Color.paper)
            .multilineTextAlignment(.center)
            .opacity(isLoading ? 0 : 1)
            .overlay {
                if isLoading {
                    ProgressView().tint(Color.onAccent)
                }
            }
            .padding(.horizontal, Space.s5)
            .padding(.vertical, Space.s3)
            .frame(maxWidth: .infinity, minHeight: ButtonMetrics.filledHeight)
            .background(fill, in: shape)
            .shadow(color: enabled ? Color.accent.opacity(0.35) : .clear, radius: 12, x: 0, y: 8)
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? ButtonMetrics.pressedScale : 1)
            .allowsHitTesting(!isLoading)
            .animation(Motion.press.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Secondary action: `raised` card fill with a hairline, `ink` label; shrinks while pressed.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let tone: Color = isEnabled ? .ink : .ruleStrong
        return configuration.label
            .typeStyle(.button)
            .foregroundStyle(tone)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.s5)
            .padding(.vertical, Space.s3)
            .frame(maxWidth: .infinity, minHeight: ButtonMetrics.filledHeight)
            .background(Color.raised, in: shape)
            .overlay(shape.strokeBorder(isEnabled ? Color.rule : Color.ruleStrong, lineWidth: ButtonMetrics.borderWidth))
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? ButtonMetrics.pressedScale : 1)
            .animation(Motion.press.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Text button: `cobalt` label (links, "Hepsini gör"); with `role: .destructive` (or a destructive
/// `Button(role:)`) an `accent` label. No container, min height 44.
struct TextButtonStyle: ButtonStyle {
    var role: ButtonRole? = nil
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isDestructive = (role ?? configuration.role) == .destructive
        let tone: Color
        if !isEnabled {
            tone = .ruleStrong
        } else if isDestructive {
            tone = configuration.isPressed ? .accentPressed : .accent
        } else {
            tone = .cobalt
        }
        return configuration.label
            .typeStyle(.button)
            .foregroundStyle(tone)
            .opacity(configuration.isPressed && !isDestructive ? Motion.pressedOpacity : 1)
            .frame(minHeight: Theme.minHit)
            .contentShape(Rectangle())
            .animation(Motion.press.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Icon-only button: 44×44 hit area, glyph `.medium` in `ink`. The caller must add an
/// `accessibilityLabel`.
struct IconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .symbolRenderingMode(.monochrome)
            .fontWeight(.medium)
            .imageScale(.medium)
            .foregroundStyle(isEnabled ? Color.ink : Color.ruleStrong)
            .opacity(configuration.isPressed ? Motion.pressedOpacity : 1)
            .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
            .contentShape(Rectangle())
            .animation(Motion.press.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Tappable rows (and v1 cards): content dims to `Motion.pressedOpacity` while pressed. The whole
/// frame is tappable, including gaps, since rows have no background.
struct PressableRowStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? Motion.pressedOpacity : 1)
            .animation(Motion.press.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

