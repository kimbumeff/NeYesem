import NeYesemCore
import SwiftUI
import UIKit

/// 1080×1350 (4:5, Instagram-friendly) share image for a recipe, in the v2 editorial style
/// (docs/design/SYSTEM.md §v3): linen paper, serif headline, the cut-out dish.
/// No cards, shadows or gradients. Always rendered in the light palette with fixed point sizes,
/// so the exported picture looks the same on every device and Dynamic Type setting.
struct RecipeShareCard: View {
    let recipe: Recipe

    static let size = CGSize(width: 1080, height: 1350)

    /// Light values of docs/design/SYSTEM.md §1.1.
    private enum Palette {
        // v3.1 "Taze ve net" light palette, fixed (the shared image never follows dark mode).
        static let paper = Color(uiColor: UIColor(hex: 0xF6F6F4))
        static let raised = Color(uiColor: UIColor(hex: 0xFFFFFF))
        static let ink = Color(uiColor: UIColor(hex: 0x141414))
        static let inkSoft = Color(uiColor: UIColor(hex: 0x6B6B66))
        static let accent = Color(uiColor: UIColor(hex: 0xD4301F))
    }

    private enum Metric {
        static let margin: CGFloat = 72
        static let heavyRule: CGFloat = 2
        static let hairline: CGFloat = 2
        static let photoHeight: CGFloat = 620
    }

    private static let maxIngredients = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            masthead
            photo
                .padding(.top, 40)
            Text(recipe.category.displayName.localizedKey)
                .font(Self.archivo(ArchivoFont.semiBold, 30))
                .tracking(3)
                .textCase(.uppercase)
                .foregroundStyle(Palette.accent)
                .padding(.top, 44)
            Text(verbatim: recipe.displayTitle)
                .font(Self.archivo(ArchivoFont.extraBold, 96))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.55)
                .padding(.top, 8)
            facts
                .padding(.top, 20)
            ingredientsLine
                .padding(.top, 18)
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, Metric.margin)
        .padding(.vertical, 64)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(Palette.paper)
        .environment(\.colorScheme, .light)
        .environment(\.locale, AppLocale.locale)
    }

    /// v3 type at a fixed size: New York (serif) for the big words, SF semibold for the rest.
    private static func archivo(_ name: String, _ size: CGFloat) -> Font {
        name == ArchivoFont.extraBold
            ? .system(size: size, weight: .bold, design: .serif)
            : .system(size: size, weight: .semibold)
    }

    // MARK: Pieces

    /// "Ne Yesem?" wordmark over a heavy ink rule, like the app's screen headers.
    private var masthead: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(verbatim: String(appLocalized: "Ne Yesem?"))
                .font(Self.archivo(ArchivoFont.extraBold, 52))
                .foregroundStyle(Palette.ink)
            Rectangle()
                .fill(Palette.ink)
                .frame(height: Metric.heavyRule)
        }
    }

    @ViewBuilder
    private var photo: some View {
        Group {
            if let name = Illustration.recipe(recipe) {
                Color.clear.overlay {
                    Image(name)
                        .resizable()
                        .scaledToFit()
                        .padding(48)
                }
            } else {
                ZStack {
                    Palette.raised
                    Image(systemName: recipe.category.symbolName)
                        .font(.system(size: 200, weight: .regular))
                        .foregroundStyle(Palette.inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Metric.photoHeight)
        .clipped()
    }

    /// "20 DK · 2 KİŞİLİK · 238 KCAL" in Archivo between hairlines.
    private var facts: some View {
        let servingCount: Int = recipe.servings
        var parts = [
            String(appLocalized: "\(recipe.cookingTimeMinutes) dk"),
            String(appLocalized: "\(servingCount) kişilik")
        ]
        if let kcal = recipe.nutrition?.kcal, kcal > 0 { parts.append("\(kcal) kcal") }
        let line = parts.joined(separator: "  ·  ").uppercased(with: AppLocale.locale)
        return VStack(alignment: .leading, spacing: 16) {
            hairline
            Text(verbatim: line)
                .font(Self.archivo(ArchivoFont.semiBold, 40))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
            hairline
        }
    }

    private var ingredientsLine: some View {
        let required = recipe.ingredients.filter { !$0.isOptional }
        let names = required.prefix(Self.maxIngredients).map(\.localizedName)
        let extra = required.count - names.count
        let list = names.joined(separator: " · ") + (extra > 0 ? "  +\(extra)" : "")
        return Text(verbatim: list)
            .font(.system(size: 34, weight: .regular, design: .serif))
            .foregroundStyle(Palette.inkSoft)
            .lineLimit(2)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            hairline
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(verbatim: String(appLocalized: "Tarifin tamamı uygulamada"))
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft)
                Spacer(minLength: 0)
                Text(verbatim: GrowthLinks.displayHost)
                    .font(Self.archivo(ArchivoFont.extraBold, 40))
                    .foregroundStyle(Palette.accent)
            }
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Palette.ink.opacity(0.18))
            .frame(height: Metric.hairline)
    }
}

/// Renders `RecipeShareCard` to an image. Main actor: `ImageRenderer` and asset lookups are UI work.
@MainActor
enum RecipeShareRenderer {
    static func render(_ recipe: Recipe) -> UIImage? {
        let renderer = ImageRenderer(content: RecipeShareCard(recipe: recipe))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(RecipeShareCard.size)
        return renderer.uiImage
    }

    /// "Mercimek Çorbası — 30 dk, 4 kişilik." then the ingredients with amounts, so the
    /// message is a usable recipe on its own (no web link).
    static func message(for recipe: Recipe) -> String {
        let recipeTitle: String = recipe.displayTitle
        let servingCount: Int = recipe.servings
        let minutes: Int = recipe.cookingTimeMinutes
        var lines = [String(appLocalized: "\(recipeTitle) — \(minutes) dk, \(servingCount) kişilik.")]
        let ingredients = recipe.ingredients.filter { !$0.isOptional }
        if !ingredients.isEmpty {
            lines.append("")
            lines.append(String(appLocalized: "Malzemeler:"))
            lines += ingredients.map { ingredient in
                let name = IngredientNames.display(ingredient.name)
                guard let amount = LocalizedQuantity.format(ingredient.quantity, ingredient.unit) else { return "- \(name)" }
                return "- \(amount) \(name)"
            }
        }
        lines.append("")
        lines.append(String(appLocalized: "Ne Yesem? ile dolabındakilerle pişir 🍳"))
        return lines.joined(separator: "\n")
    }
}
