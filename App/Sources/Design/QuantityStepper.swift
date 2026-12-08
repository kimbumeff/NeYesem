import SwiftUI

/// `[ − | 4 | + ] kişi` (docs/design/SYSTEM.md §5.10): 44pt tall, 1pt `ruleStrong` border,
/// `Radius.control`, hairline separators, value in `numeralM`, unit word in `meta`.
/// One adjustable VoiceOver element (swipe up/down), label e.g. "Porsiyon", value "4 kişi".
/// Give it an `accessibilityIdentifier` for UI tests; the inner buttons are not separate elements.
struct QuantityStepper: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let unit: String?
    private let label: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = 44
    static let valueMinWidth: CGFloat = 56

    /// Decimal amounts (pantry): `step` e.g. 0.5. Pass localized `unit` and `label`.
    init(value: Binding<Double>, in range: ClosedRange<Double>, step: Double = 1, unit: String? = nil, label: String) {
        _value = value
        self.range = range
        self.step = step
        self.unit = unit
        self.label = label
    }

    /// Whole numbers (servings).
    init(value: Binding<Int>, in range: ClosedRange<Int>, step: Int = 1, unit: String? = nil, label: String) {
        _value = Binding(
            get: { Double(value.wrappedValue) },
            set: { value.wrappedValue = Int($0.rounded()) }
        )
        self.range = Double(range.lowerBound)...Double(range.upperBound)
        self.step = Double(step)
        self.unit = unit
        self.label = label
    }

    private var canDecrement: Bool { value - step >= range.lowerBound - 0.0001 }
    private var canIncrement: Bool { value + step <= range.upperBound + 0.0001 }

    var body: some View {
        HStack(alignment: .center, spacing: Space.s2) {
            HStack(spacing: 0) {
                Button {
                    change(by: -step)
                } label: {
                    Image(systemName: "minus")
                }
                .buttonStyle(IconButtonStyle())
                .disabled(!canDecrement)

                Rule(.hair, axis: .vertical)

                Text(verbatim: valueText)
                    .typeStyle(.numeralM)
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .frame(minWidth: QuantityStepper.valueMinWidth)
                    .padding(.horizontal, Space.s2)
                    .countTransition(value: value)

                Rule(.hair, axis: .vertical)

                Button {
                    change(by: step)
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(IconButtonStyle())
                .disabled(!canIncrement)
            }
            .frame(height: QuantityStepper.height)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .strokeBorder(Color.ruleStrong, lineWidth: 1)
            )

            if let unit {
                Text(verbatim: unit)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: spokenValue))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                change(by: step)
            case .decrement:
                change(by: -step)
            @unknown default:
                break
            }
        }
    }

    private func change(by delta: Double) {
        let next = min(max(value + delta, range.lowerBound), range.upperBound)
        guard next != value else { return }
        value = next
    }

    /// "4", "1,5" (app locale decimals, at most two fraction digits).
    private var valueText: String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(AppLocale.locale))
    }

    private var spokenValue: String {
        guard let unit else { return valueText }
        return "\(valueText) \(unit)"
    }
}
