import SwiftUI

/// One row of a cookbook "contents" index (docs/design/SYSTEM.md §5.8):
/// `Çorba ········· 34`. Name in `lede`, decorative dot leader in `rule`, count in `numeralM` in
/// the category tint (or `inkSoft`). Hairline under, min height 52. At accessibility sizes the
/// leader disappears and the count moves under the name. Wrap it in a `Button`/`NavigationLink`
/// with `PressableRowStyle`; VoiceOver reads "Çorba, 34 tarif".
struct ContentsListRow: View {
    let title: String
    let contentsCount: Int
    var countColor: Color = .inkSoft
    /// Optional leading index number ("01").
    var number: Int? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let minHeight: CGFloat = 52

    init(title: String, count: Int, countColor: Color = .inkSoft, number: Int? = nil) {
        self.title = title
        self.contentsCount = count
        self.countColor = countColor
        self.number = number
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        titleText
                        countText
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                        if let number {
                            Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                                .typeStyle(.numeralS)
                                .foregroundStyle(Color.inkSoft)
                        }
                        titleText
                        DotLeader()
                            .stroke(Color.rule, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0, 6]))
                            .frame(minWidth: Space.s4, maxWidth: .infinity)
                            .frame(height: 4)
                            .accessibilityHidden(true)
                        countText
                    }
                }
            }
            .padding(.vertical, Space.s3)
            .frame(minHeight: ContentsListRow.minHeight)
            Rule(.hair)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(contentsSpokenLabel))
        .accessibilityAddTraits(.isButton)
    }

    private var titleText: some View {
        Text(verbatim: title)
            .typeStyle(.lede)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            // The dot leader gives way first: "Atıştırmalık" must not break into "Atıştırmalı/k".
            .layoutPriority(1)
    }

    private var countText: some View {
        Text(verbatim: "\(contentsCount)")
            .typeStyle(.numeralM)
            .foregroundStyle(countColor)
    }

    private var contentsSpokenLabel: String {
        let contentsTitle: String = title
        return String(appLocalized: "\(contentsTitle), \(contentsCount) tarif")
    }
}

/// Baseline dots between a contents entry and its count (decorative).
private struct DotLeader: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2, y: rect.midY))
        path.addLine(to: CGPoint(x: max(rect.minX + 2, rect.maxX - 2), y: rect.midY))
        return path
    }
}
