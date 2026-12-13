import NeYesemCore
import SwiftUI

/// "Mutfak Rehberi": an index of technique guides, the unit converter, the ingredient encyclopedia
/// and curated collections, plus a technique of the day (UX.md §10, index pattern). Push inside a
/// NavigationStack (or wrap in one when presenting as a sheet). Needs `KitchenStore` and
/// `AppAnalytics` in the environment.
/// - Parameter remoteJSON: Remote Config `curated_collections_json` value (nil → bundled).
struct KitchenGuideHub: View {
    var remoteJSON: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                header
                index
                techniqueOfTheDay
                CuratedCollectionsRail(remoteJSON: remoteJSON, title: String(appLocalized: "Öne çıkan koleksiyonlar"))
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s10)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Mutfak Rehberi")
        .navigationBarTitleDisplayMode(.large)
        .accessibilityIdentifier("knowledge.hub")
    }

    private var header: some View {
        Text("Pilavın tane tane olmasından fırının derecesine, mutfakta aklına takılan her şey burada.")
            .typeStyle(.lede)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: Theme.readingWidth, alignment: .leading)
    }

    /// Numbered contents of the guide.
    private var index: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.heavy)
            NavigationLink {
                TechniqueGuidesView()
            } label: {
                KitchenGuideIndexRow(number: 1, title: String(appLocalized: "Teknikler"),
                                     subtitle: String(appLocalized: "\(KnowledgeContent.techniques.count) adım adım rehber"))
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("hub.techniques")

            NavigationLink {
                KitchenConverterView()
            } label: {
                KitchenGuideIndexRow(number: 2, title: String(appLocalized: "Ölçü çevirici"),
                                     subtitle: String(appLocalized: "Bardak, kaşık, gram, fırın"))
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("hub.converter")

            NavigationLink {
                IngredientEncyclopediaView()
            } label: {
                KitchenGuideIndexRow(number: 3, title: String(appLocalized: "Malzemeler"),
                                     subtitle: String(appLocalized: "\(KnowledgeContent.illustratedIngredients.count) malzeme rehberi"))
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("hub.encyclopedia")

            NavigationLink {
                CuratedCollectionsListView(remoteJSON: remoteJSON)
            } label: {
                KitchenGuideIndexRow(number: 4, title: String(appLocalized: "Koleksiyonlar"),
                                     subtitle: String(appLocalized: "Seçilmiş tarif listeleri"))
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("hub.collections")
        }
    }

    @ViewBuilder
    private var techniqueOfTheDay: some View {
        let guides = KnowledgeContent.techniques
        if !guides.isEmpty {
            let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 1
            let guide = guides[day % guides.count]
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "Günün püf noktası"))
                NavigationLink {
                    TechniqueGuideDetailView(guide: guide)
                } label: {
                    TechniqueGuideRow(guide: guide)
                }
                .buttonStyle(PressableRowStyle())
                .accessibilityIdentifier("hub.tipOfTheDay")
            }
        }
    }
}

/// "01  Teknikler / 24 adım adım rehber  →" with a hairline under.
private struct KitchenGuideIndexRow: View {
    let number: Int
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .typeStyle(.lede)
                        .foregroundStyle(Color.ink)
                    Text(verbatim: subtitle)
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: Space.s2)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Space.s4)
            .frame(minHeight: Theme.minRowHeight)
            Rule(.hair)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: subtitle))
        .accessibilityAddTraits(.isButton)
    }
}
