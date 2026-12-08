import SwiftUI
import UIKit

// Small pieces shared by the pantry, shopping and pantry-input screens (docs/design/screens/
// pantry.md, shopping.md, pantry-input.md). They only combine the v2 tokens and components from
// App/Sources/Design; no new visual values.

/// Index heading "MANAV ··········· 3" (IndexRow): kicker, dot leader in `rule`, `numeralS` count.
/// At accessibility sizes the leader disappears and the count moves under the title.
/// One VoiceOver header element: label = title, value = "3 ürün".
struct ShelfIndexHeader: View {
    let title: String
    let count: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, count: Int) {
        self.title = title
        self.count = count
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Kicker(title)
                    countText
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .center, spacing: Space.s2) {
                    Kicker(title)
                    ShelfDotLeader()
                        .stroke(Color.rule, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 5]))
                        .frame(minWidth: Space.s4, maxWidth: .infinity)
                        .frame(height: Space.s1)
                        .accessibilityHidden(true)
                    countText
                }
            }
        }
        .padding(.vertical, Space.s2)
        .frame(minHeight: Theme.minHit)
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(String(localized: "\(count) ürün")))
        .accessibilityAddTraits(.isHeader)
    }

    private var countText: some View {
        Text(verbatim: "\(count)")
            .typeStyle(.numeralS)
            .foregroundStyle(Color.inkSoft)
            .countTransition(value: count)
    }
}

/// Baseline dots between an index title and its count (decorative).
struct ShelfDotLeader: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2, y: rect.midY))
        path.addLine(to: CGPoint(x: max(rect.minX + 2, rect.maxX - 2), y: rect.midY))
        return path
    }
}

/// Inline `[ − | + ]` (InlineStepper): two 44×44 icon buttons in a 1pt `ruleStrong` frame with a
/// hairline between. The buttons are separate VoiceOver elements ("Yoğurt azalt" / "Yoğurt artır").
struct ShelfStepper: View {
    let name: String
    let minusID: String
    let plusID: String
    var canDecrement: Bool = true
    /// Spoken value of both buttons (e.g. the current amount "2 L").
    var spokenValue: String? = nil
    /// Spoken hint, e.g. how much one tap changes.
    var spokenHint: String? = nil
    let onMinus: () -> Void
    let onPlus: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            stepButton(symbol: "minus", label: String(localized: "\(name) azalt"), id: minusID, action: onMinus)
                .disabled(!canDecrement)
            Rule(.hair, axis: .vertical)
            stepButton(symbol: "plus", label: String(localized: "\(name) artır"), id: plusID, action: onPlus)
        }
        .frame(height: Theme.minHit)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .strokeBorder(Color.ruleStrong, lineWidth: 1)
        )
        .fixedSize(horizontal: true, vertical: false)
    }

    private func stepButton(symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(IconButtonStyle())
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: spokenValue ?? ""))
        .accessibilityHint(Text(verbatim: spokenHint ?? ""))
        .accessibilityIdentifier(id)
    }
}

/// "4 adet": the number in `numeralS` (`ink`), the unit word in `footnote` (`inkSoft`).
/// A single `Text`, so UI tests read it as one static text with the label "4 adet".
struct ShelfAmountText: View {
    let text: String
    var isDimmed: Bool = false

    @ScaledMetric(relativeTo: .subheadline) private var numeralSize: CGFloat = TypeRole.numeralS.baseSize

    init(text: String, isDimmed: Bool = false) {
        self.text = text
        self.isDimmed = isDimmed
    }

    var body: some View {
        composed
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    private var composed: Text {
        let parts = text.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        let numberColor: Color = isDimmed ? .inkSoft : .ink
        guard parts.count == 2 else {
            return Text(verbatim: text)
                .font(TypeRole.numeralS.font(scaledSize: numeralSize))
                .foregroundStyle(numberColor)
        }
        let number = Text(verbatim: String(parts[0]))
            .font(TypeRole.numeralS.font(scaledSize: numeralSize))
            .foregroundStyle(numberColor)
        let unit = Text(verbatim: " " + String(parts[1]))
            .font(.footnote)
            .foregroundStyle(Color.inkSoft)
        return number + unit
    }
}

/// Non-blocking strip at the bottom (PlacedToast, SYSTEM.md §5.15): `ink` fill, `onInk` `meta`
/// text, up to two underlined actions. The caller places it, times it out and announces it.
struct ShelfToast: View {
    struct Action {
        let title: String
        /// VoiceOver label when it should differ from the visible title.
        var spokenLabel: String? = nil
        var identifier: String? = nil
        let perform: () -> Void
    }

    let message: String
    var primary: Action? = nil
    var secondary: Action? = nil

    var body: some View {
        AdaptiveStack(verticalAlignment: .center, spacing: Space.s3) {
            Text(verbatim: message)
                .typeStyle(.meta)
                .foregroundStyle(Color.onInk)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let secondary {
                actionButton(secondary)
            }
            if let primary {
                actionButton(primary)
            }
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s2)
        .frame(maxWidth: .infinity, minHeight: Theme.minHit, alignment: .leading)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func actionButton(_ action: Action) -> some View {
        Button(action: action.perform) {
            Text(verbatim: action.title)
                .typeStyle(.button)
                .underline()
                .foregroundStyle(Color.onInk)
                .frame(minHeight: Theme.minHit)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(Text(verbatim: action.spokenLabel ?? action.title))
        .accessibilityIdentifier(action.identifier ?? "")
    }
}

extension View {
    /// Text field surface (SYSTEM.md §5.13): `raised` fill (or `paper` inside a `raised` sheet),
    /// 1pt `ruleStrong` border, `Radius.control`, min height 48, `Space.s4` leading padding.
    func shelfFieldSurface(onRaised: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        return self
            .padding(.leading, Space.s4)
            .padding(.trailing, Space.s1)
            .frame(minHeight: Space.s12)
            .background(onRaised ? Color.paper : Color.raised, in: shape)
            .overlay(shape.strokeBorder(Color.ruleStrong, lineWidth: 1))
    }

    /// Opacity + `Motion.appearRise` rise for toasts; opacity only under Reduce Motion.
    func shelfToastTransition(reduceMotion: Bool) -> some View {
        let transition: AnyTransition = reduceMotion
            ? .opacity
            : .opacity.combined(with: .offset(y: Motion.appearRise))
        return self.transition(transition)
    }
}

/// How long a toast stays: 4 s (`base`), 8 s while VoiceOver runs (SYSTEM.md §5.15).
enum ShelfToastTiming {
    static let base: Double = 4
    static let shopping: Double = 5
    static let voiceOver: Double = 8

    @MainActor
    static func seconds(_ base: Double) -> Double {
        UIAccessibility.isVoiceOverRunning ? max(base, voiceOver) : base
    }
}
