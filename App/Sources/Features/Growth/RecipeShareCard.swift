import NeYesemCore
import SwiftUI
import UIKit

/// 1080×1350 (4:5, Instagram-friendly) share image for a recipe. Always rendered in the light
/// palette with fixed point sizes, so the exported picture looks the same on every device.
struct RecipeShareCard: View {
    let recipe: Recipe

    static let size = CGSize(width: 1080, height: 1350)

    /// Light values of docs/design/SYSTEM.md §1.1 (v1 names: card → paper, well → raised,
    /// tomato → accent, saffron → mustard).
    private enum Palette {
        static let paper = Color(uiColor: UIColor(hex: 0xF4F1EA))
        static let card = Color(uiColor: UIColor(hex: 0xF4F1EA))
        static let well = Color(uiColor: UIColor(hex: 0xECE7DD))
        static let ink = Color(uiColor: UIColor(hex: 0x191612))
        static let inkSoft = Color(uiColor: UIColor(hex: 0x6A6359))
        static let tomato = Color(uiColor: UIColor(hex: 0xB8331E))
        static let saffron = Color(uiColor: UIColor(hex: 0x8A5E00))
        static let olive = Color(uiColor: UIColor(hex: 0x4C6A27))
    }

    private static let maxIngredients = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            header
            artwork
            VStack(alignment: .leading, spacing: 26) {
                Text(recipe.title)
                    .font(.system(size: 74, weight: .bold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                stats
                ingredientsLine
            }
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, 72)
        .padding(.vertical, 64)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background {
            ZStack(alignment: .top) {
                Palette.paper
                LinearGradient(
                    colors: [Palette.saffron.opacity(0.22), Palette.tomato.opacity(0.05), Color.clear],
                    startPoint: .top,
                    endPoint: .center
                )
            }
        }
        .environment(\.colorScheme, .light)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 18) {
            Image(systemName: "fork.knife.circle.fill")
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(Palette.tomato)
            Text("Ne Yesem?")
                .font(.system(size: 52, weight: .bold, design: .serif))
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
            Text("\(recipe.category.emoji) \(recipe.category.displayName.localizedKey)")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Palette.well, in: Capsule())
        }
    }

    @ViewBuilder
    private var artwork: some View {
        let shape = RoundedRectangle(cornerRadius: 48, style: .continuous)
        Group {
            if let name = Illustration.recipe(recipe) {
                Color.clear.overlay {
                    Image(name)
                        .resizable()
                        .scaledToFill()
                }
            } else {
                ZStack {
                    recipe.category.gradient
                    Text(recipe.category.emoji)
                        .font(.system(size: 260))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 600)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.black.opacity(0.06), lineWidth: 2))
        .shadow(color: Palette.tomato.opacity(0.18), radius: 30, x: 0, y: 18)
    }

    private var stats: some View {
        let servingCount: Int = recipe.servings
        return HStack(spacing: 18) {
            stat(symbol: "clock.fill", text: String(localized: "\(recipe.cookingTimeMinutes) dk"), tint: Palette.saffron)
            stat(symbol: "person.2.fill", text: String(localized: "\(servingCount) kişilik"), tint: Palette.olive)
            if let kcal = recipe.nutrition?.kcal, kcal > 0 {
                stat(symbol: "flame.fill", text: "\(kcal) kcal", tint: Palette.tomato)
            }
        }
    }

    private func stat(symbol: String, text: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 16)
        .background(Palette.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.well, lineWidth: 2))
    }

    private var ingredientsLine: some View {
        let required = recipe.ingredients.filter { !$0.isOptional }
        let names = required.prefix(Self.maxIngredients).map(\.displayName)
        let extra = required.count - names.count
        let list = names.joined(separator: " · ") + (extra > 0 ? "  +\(extra)" : "")
        return Text(list)
            .font(.system(size: 34, weight: .medium, design: .rounded))
            .foregroundStyle(Palette.inkSoft)
            .lineLimit(2)
    }

    private var footer: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Tarifin tamamı uygulamada")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.inkSoft)
                Text(GrowthLinks.displayHost)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.tomato)
            }
            Spacer(minLength: 0)
            Text("🍳")
                .font(.system(size: 72))
        }
        .padding(32)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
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

    /// "Mercimek Çorbası — 30 dk, 4 kişilik…" plus the recipe link.
    static func message(for recipe: Recipe) -> String {
        let link: String = GrowthLinks.recipe(id: recipe.id).absoluteString
        let recipeTitle: String = recipe.title
        let servingCount: Int = recipe.servings
        return String(localized: "\(recipeTitle) — \(recipe.cookingTimeMinutes) dk, \(servingCount) kişilik. Ne Yesem? ile dolabındakilerle pişir 🍳\n\(link)")
    }
}
