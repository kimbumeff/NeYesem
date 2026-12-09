import SwiftUI

/// Hairlines and rules (docs/design/SYSTEM.md §3.4, §v3). v3 separates with cards and space; the
/// ink rules of v2 render as quiet `rule` hairlines so no screen shows a black bar.
/// Decorative: hidden from VoiceOver.
struct Rule: View {
    enum Style {
        /// 1px `rule`: between list rows, under the nav bar.
        case hair
        /// 1px `ink`: over a `SectionHeader.kicker`.
        case section
        /// 2pt `ink`: over a `SectionHeader.headline`, masthead top.
        case heavy
        /// 1px + 2pt gap + 1px `ink`: paywall price block top only.
        case double
        /// 2pt category tint, 24pt long: under contents-list counts / category kickers.
        case category(Color)
        /// 2pt `cobalt`, vertical: leading edge of Chef answers.
        case chef
    }

    var style: Style = .hair
    var axis: Axis = .horizontal
    @Environment(\.displayScale) private var displayScale

    init(_ style: Style = .hair, axis: Axis = .horizontal) {
        self.style = style
        self.axis = axis
    }

    static let heavyWidth: CGFloat = 2
    static let doubleGap: CGFloat = 2
    static let categoryLength: CGFloat = 24

    var body: some View {
        Group {
            switch style {
            case .hair:
                line(Color.rule, thickness: Theme.hairline(displayScale))
            case .section, .heavy:
                line(Color.rule, thickness: Theme.hairline(displayScale))
            case .double:
                doubleRule
            case .category(let tint):
                line(tint, thickness: Rule.heavyWidth, length: Rule.categoryLength)
            case .chef:
                line(Color.cobalt, thickness: Rule.heavyWidth)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var doubleRule: some View {
        let hair = Theme.hairline(displayScale)
        if axis == .horizontal {
            VStack(spacing: Rule.doubleGap) {
                line(Color.ruleStrong, thickness: hair)
                line(Color.ruleStrong, thickness: hair)
            }
        } else {
            HStack(spacing: Rule.doubleGap) {
                line(Color.ruleStrong, thickness: hair)
                line(Color.ruleStrong, thickness: hair)
            }
        }
    }

    /// A filled bar `thickness` thick along `axis`; full length unless `length` is given.
    @ViewBuilder
    private func line(_ color: Color, thickness: CGFloat, length: CGFloat? = nil) -> some View {
        if axis == .horizontal {
            Rectangle()
                .fill(color)
                .frame(width: length, height: thickness)
                .frame(maxWidth: length == nil ? .infinity : nil, alignment: .leading)
        } else {
            Rectangle()
                .fill(color)
                .frame(width: thickness, height: length)
                .frame(maxHeight: length == nil ? .infinity : nil, alignment: .top)
        }
    }
}
