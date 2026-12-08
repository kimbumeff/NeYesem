import NeYesemCore
import SwiftUI

/// All technique guides grouped by section, searchable. Push inside a NavigationStack.
struct TechniqueGuidesView: View {
    @State private var query = ""

    var body: some View {
        let guides = TechniqueLibrary.search(query, in: KnowledgeContent.techniques)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if guides.isEmpty {
                    EmptyStateView(
                        symbol: "magnifyingglass",
                        title: String(localized: "Rehber bulunamadı"),
                        message: String(localized: "Farklı bir kelime dene; örneğin “pilav”, “hamur” ya da “yoğurt”."),
                        tint: .saffron
                    )
                }
                ForEach(TechniqueGroup.allCases, id: \.self) { group in
                    let items = guides.filter { $0.group == group }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeading(title: group.displayName.localizedKey, trailing: String(localized: "\(items.count) rehber"),
                                           symbol: group.symbolName, tint: group.tint)
                            ForEach(items) { guide in
                                NavigationLink {
                                    TechniqueGuideDetailView(guide: guide)
                                } label: {
                                    TechniqueGuideRow(guide: guide)
                                }
                                .buttonStyle(PressableCardStyle())
                                .accessibilityIdentifier("technique.\(guide.id)")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Teknik Rehberleri")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Teknik ara")
        .accessibilityIdentifier("knowledge.techniques")
    }
}

/// Card row: emoji disc, serif title, two-line summary and step count.
struct TechniqueGuideRow: View {
    let guide: TechniqueGuide

    var body: some View {
        HStack(spacing: 14) {
            Text(guide.emoji)
                .font(.system(size: 30))
                .frame(width: 58, height: 58)
                .background(guide.group.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(guide.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                Text(guide.summary)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                MetaPill(symbol: "list.number", text: String(localized: "\(guide.steps.count) adım"), tint: guide.group.tint)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.inkSoft.opacity(0.5))
                .accessibilityHidden(true)
        }
        .padding(14)
        .cardSurface()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Rehberi açar")
    }
}

/// One guide: hero, numbered steps with tips, common mistakes and related ingredients.
struct TechniqueGuideDetailView: View {
    let guide: TechniqueGuide

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                hero
                stepsSection
                if !guide.mistakes.isEmpty { mistakesSection }
                if !guide.relatedIngredients.isEmpty { ingredientsSection }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("technique.detail.\(guide.id)")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(guide.emoji)
                    .font(.system(size: 52))
                    .frame(width: 84, height: 84)
                    .background(Color.white.opacity(0.25), in: Circle())
                    .accessibilityHidden(true)
                Spacer()
                Text(guide.group.displayName.localizedKey
                        .uppercased(with: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "tr")))
                    .font(.eyebrow)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.22), in: Capsule())
            }
            Text(guide.title)
                .font(.display(28))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
            Text(guide.summary)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [guide.group.tint.opacity(0.85), guide.group.tint],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        )
        .softShadow()
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Adım adım"), trailing: String(localized: "\(guide.steps.count) adım"),
                           symbol: "list.number", tint: guide.group.tint)
            ForEach(Array(guide.steps.enumerated()), id: \.offset) { index, step in
                TechniqueStepCard(number: index + 1, step: step, tint: guide.group.tint)
            }
        }
    }

    private var mistakesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Sık yapılan hatalar"), symbol: "exclamationmark.triangle.fill", tint: .tomato)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(guide.mistakes, id: \.self) { mistake in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.tomato)
                            .accessibilityHidden(true)
                        Text(mistake)
                            .font(.subheadline)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "İlgili malzemeler"), symbol: "basket.fill", tint: .olive)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(guide.relatedIngredients, id: \.self) { name in
                        if let entry = KnowledgeContent.ingredientGuide(for: name) {
                            NavigationLink {
                                IngredientDetailView(guide: entry)
                            } label: {
                                IngredientChip(name: name, category: entry.category, isLink: true)
                            }
                            .buttonStyle(PressableCardStyle())
                        } else {
                            IngredientChip(name: name, category: CategoryGuesser.guess(name), isLink: false)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .padding(.horizontal, -20)
        }
    }
}

/// Numbered step with an optional saffron tip box.
struct TechniqueStepCard: View {
    let number: Int
    let step: TechniqueStep
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 32, height: 32)
                .background(tint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text(step.text)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let tip = step.tip {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(Color.saffron)
                            .accessibilityHidden(true)
                        Text(tip)
                            .font(.subheadline)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.saffron.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("İpucu: \(tip)")
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Adım \(number)")
        .accessibilityValue(step.tip.map { (tip: String) in String(localized: "\(step.text). İpucu: \(tip)") } ?? step.text)
    }
}

/// Ingredient capsule with its thumbnail; a chevron when it opens the encyclopedia.
struct IngredientChip: View {
    let name: String
    let category: FoodCategory
    var isLink = false

    var body: some View {
        HStack(spacing: 8) {
            IngredientThumbnail(normalizedName: TextNormalizer.normalizeIngredient(name), category: category, size: 28)
            Text(TextNormalizer.capitalizedTurkish(name))
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            if isLink {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .frame(minHeight: 40)
        .background(Color.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.rule, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TextNormalizer.capitalizedTurkish(name))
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
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Nasıl yapılır?"), symbol: "graduationcap.fill", tint: .plum)
                ForEach(guides) { guide in
                    NavigationLink {
                        TechniqueGuideDetailView(guide: guide)
                    } label: {
                        TechniqueGuideRow(guide: guide)
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("recipe.technique.\(guide.id)")
                }
            }
        }
    }
}
