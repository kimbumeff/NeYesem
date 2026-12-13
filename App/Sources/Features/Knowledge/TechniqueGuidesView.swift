import NeYesemCore
import SwiftUI

/// All technique guides grouped by section, searchable. Push inside a NavigationStack.
struct TechniqueGuidesView: View {
    @State private var query = ""

    var body: some View {
        let guides = TechniqueLibrary.search(query, in: KnowledgeContent.techniques)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.sectionGap) {
                if guides.isEmpty {
                    FolioEmptyBlock(
                        title: String(appLocalized: "Rehber bulunamadı"),
                        message: String(appLocalized: "Farklı bir kelime dene; örneğin “pilav”, “hamur” ya da “yoğurt”.")
                    )
                }
                ForEach(TechniqueGroup.allCases, id: \.self) { group in
                    let items = guides.filter { $0.group == group }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            SectionHeader(group.displayName.localizedKey, count: items.count)
                            ForEach(items) { guide in
                                NavigationLink {
                                    TechniqueGuideDetailView(guide: guide)
                                } label: {
                                    TechniqueGuideRow(guide: guide)
                                }
                                .buttonStyle(PressableRowStyle())
                                .accessibilityIdentifier("technique.\(guide.id)")
                            }
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Teknik Rehberleri")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Teknik ara")
        .accessibilityIdentifier("knowledge.techniques")
    }
}

/// Ruled row: guide picture (when it has one), title, two-line summary, step count numeral.
struct TechniqueGuideRow: View {
    let guide: TechniqueGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Space.s3) {
                if let art = TechniqueArt.hero(for: guide.id) {
                    PlateImage(assetName: art, title: guide.displayTitle, size: .m)
                }
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text(verbatim: guide.displayTitle)
                        .typeStyle(.rowTitle)
                        .foregroundStyle(Color.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: guide.displaySummary)
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("\(guide.steps.count) adım")
                        .typeStyle(.numeralS)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Theme.rowPadding)
            .frame(minHeight: Theme.minRowHeight)
            Rule(.hair)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Rehberi açar")
    }
}

/// One guide: kicker + headline, numbered steps with tips, common mistakes, related ingredients.
struct TechniqueGuideDetailView: View {
    let guide: TechniqueGuide

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                hero
                stepsSection
                if !guide.displayMistakes.isEmpty { mistakesSection }
                if !guide.relatedIngredients.isEmpty { ingredientsSection }
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s10)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(guide.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("technique.detail.\(guide.id)")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            TechniqueHeroArt(guideID: guide.id, title: guide.displayTitle)
                .padding(.bottom, Space.s2)
            Kicker(guide.group.displayName.localizedKey)
            Text(verbatim: guide.displayTitle)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: guide.displaySummary)
                .typeStyle(.lede)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(String(appLocalized: "Adım adım"), variant: .headline,
                          subtitle: String(appLocalized: "\(guide.steps.count) adım"))
            ForEach(Array(guide.displaySteps.enumerated()), id: \.offset) { index, step in
                TechniqueStepCard(number: index + 1, step: step)
            }
        }
    }

    private var mistakesSection: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Sık yapılan hatalar"))
            ForEach(guide.displayMistakes, id: \.self) { mistake in
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text(verbatim: "—")
                        .foregroundStyle(Color.accent)
                        .accessibilityHidden(true)
                    Text(verbatim: mistake)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .typeStyle(.reading)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "İlgili malzemeler"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Space.s5) {
                    ForEach(guide.relatedIngredients, id: \.self) { name in
                        if let entry = KnowledgeContent.ingredientGuide(for: name) {
                            NavigationLink {
                                IngredientDetailView(guide: entry)
                            } label: {
                                IngredientChip(name: name, category: entry.category, isLink: true)
                            }
                            .buttonStyle(PressableRowStyle())
                        } else {
                            IngredientChip(name: name, category: CategoryGuesser.guess(name), isLink: false)
                        }
                    }
                }
                .padding(.vertical, Space.s1)
            }
        }
    }
}

/// Numbered step: `numeralM` number in `accent`, `reading` text, optional tip behind a 2pt
/// mustard leading rule. Hairline under.
struct TechniqueStepCard: View {
    let number: Int
    let step: TechniqueStep

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                    .typeStyle(.numeralM)
                    .foregroundStyle(Color.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.s3) {
                    Text(verbatim: step.text)
                        .typeStyle(.reading)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let tip = step.tip {
                        HStack(alignment: .top, spacing: Space.s3) {
                            Rectangle()
                                .fill(Color.mustard)
                                .frame(width: Rule.heavyWidth)
                            Text(verbatim: tip)
                                .typeStyle(.callout)
                                .foregroundStyle(Color.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, Space.s4)
            Rule(.hair)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Adım \(number)")
        .accessibilityValue(step.tip.map { (tip: String) -> String in
            let text: String = step.text
            return String(appLocalized: "\(text). İpucu: \(tip)")
        } ?? step.text)
    }
}

/// Ingredient on a small plate with its name under it (a link when it opens the encyclopedia).
struct IngredientChip: View {
    let name: String
    let category: FoodCategory
    var isLink = false

    var body: some View {
        VStack(alignment: .center, spacing: Space.s1) {
            PlateImage(ingredient: TextNormalizer.normalizeIngredient(name), size: .s)
            Text(verbatim: IngredientNames.display(name))
                .typeStyle(.meta)
                .foregroundStyle(isLink ? Color.cobalt : Color.ink)
                .lineLimit(1)
        }
        .frame(minWidth: Theme.minRowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(IngredientNames.display(name))
        .accessibilityAddTraits(isLink ? .isLink : [])
    }
}

// MARK: - Recipe detail link

/// Finds the technique guides worth linking from a recipe ("Nasıl yapılır?").
@MainActor
enum TechniqueGuideLink {
    static func relevant(for recipe: Recipe, limit: Int = 2) -> [TechniqueGuide] {
        TechniqueLibrary.relevant(for: recipe, in: KnowledgeContent.techniques, limit: limit)
    }
}

/// Drop-in "Nasıl yapılır?" section for the recipe detail screen; renders nothing when no
/// guide fits the recipe.
struct RecipeTechniqueSection: View {
    let recipe: Recipe

    var body: some View {
        let guides = TechniqueGuideLink.relevant(for: recipe)
        if !guides.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(String(appLocalized: "Nasıl yapılır?"))
                ForEach(guides) { guide in
                    NavigationLink {
                        TechniqueGuideDetailView(guide: guide)
                    } label: {
                        TechniqueGuideRow(guide: guide)
                    }
                    .buttonStyle(PressableRowStyle())
                    .accessibilityIdentifier("recipe.technique.\(guide.id)")
                }
            }
        }
    }
}
