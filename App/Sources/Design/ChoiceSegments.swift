import SwiftUI

/// v3 segmented choice (SYSTEM.md §v3): a soft track with a raised pill that slides to the
/// picked option. Replaces `UISegmentedControl` so the control matches cards and capsules.
/// Every option is a button labelled with its title (UI tests: `app.buttons["Tüm Tarifler"]`).
/// At accessibility sizes the options stack vertically so long Turkish titles never clip.
struct ChoiceSegments<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: String
        var id: String { title }
    }

    private let options: [Option]
    @Binding private var selection: Value
    private let identifier: String

    @Namespace private var pillSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static var inset: CGFloat { 3 }
    private static var segmentHeight: CGFloat { Theme.minHit - 2 * inset }

    init(_ options: [Option], selection: Binding<Value>, identifier: String = "") {
        self.options = options
        _selection = selection
        self.identifier = identifier
    }

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        let layout = isAX ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(options) { option in
                segment(option, isAX: isAX)
            }
        }
        .padding(Self.inset)
        .background(
            RoundedRectangle(cornerRadius: Radius.control + Self.inset, style: .continuous)
                .fill(Color.rule.opacity(0.7))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func segment(_ option: Option, isAX: Bool) -> some View {
        let isSelected = option.value == selection
        return Button {
            guard !isSelected else { return }
            withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) {
                selection = option.value
            }
        } label: {
            Text(verbatim: option.title)
                .typeStyle(.callout)
                // Same weight in both states: the bolder selected title no longer fits and gets
                // cut ("Dolabımdakile…"); the raised pill already marks the selection.
                .fontWeight(.medium)
                .foregroundStyle(isSelected ? Color.ink : Color.inkSoft)
                // One line in both layouts: at AX sizes the stacked segment is full width, and a
                // long single word ("Dolabımdakilerle") shrinks instead of breaking mid-word.
                .lineLimit(1)
                .minimumScaleFactor(isAX ? 0.5 : 0.7)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.s2)
                .padding(.vertical, isAX ? Space.s2 : 0)
                .frame(maxWidth: .infinity, minHeight: Self.segmentHeight)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                            .fill(Color.raised)
                            .shadow(color: Color.shadowWarm.opacity(0.12), radius: 4, y: 1)
                            .matchedGeometryEffect(id: "pill", in: pillSpace)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .sensoryFeedback(.selection, trigger: isSelected) { _, nowSelected in nowSelected }
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

extension ChoiceSegments where Value: CaseIterable & Identifiable, Value.AllCases: RandomAccessCollection {
    /// Options for every case of an enum, titled by `title`.
    init(selection: Binding<Value>, identifier: String = "", title: (Value) -> String) {
        self.init(Value.allCases.map { Option(value: $0, title: title($0)) }, selection: selection, identifier: identifier)
    }
}
