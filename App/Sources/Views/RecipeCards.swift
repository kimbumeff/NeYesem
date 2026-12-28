import NeYesemCore
import SwiftUI
import UIKit

// Recipe rows and rail items (docs/design/SYSTEM.md §5.4–5.6, §v3). v3: each recipe is a warm
// card, the cut-out dish sits on a linen bed, title in New York, owned ingredients as a stack.

// MARK: - Ruled recipe row

/// What the row's meta line adds after "20 dk · kolay" (docs/design/screens/recipes.md "Mod farkları").
enum RecipeRowDetail {
    /// Time · difficulty only.
    case standard
    /// "· 1 malzeme eksik: biber", the missing name in `accent`.
    case missingName
    /// "· 3 malzeme eksik" when something is missing.
    case missingCount
}

/// RecipeRow (SYSTEM.md §5.4, §v3): a card with the dish on a linen bed, New York title, `meta`
/// fact line and `IngredientStack`. Vertical at accessibility sizes. One VoiceOver element whose label
/// contains the title and, when shown, the "1 malzeme eksik" phrase (UI tests match on both).
struct RuledRecipeRow: View {
    let match: RecipeMatch
    var detail: RecipeRowDetail = .standard
    var plate: Plate = .m
    /// Leading slot for a user photo (library); `nil` uses the recipe artwork.
    var photo: UIImage? = nil
    /// The user's allergens this recipe contains (search results only); shown as a warning line.
    var allergenWarning: Set<Allergen> = []

    var body: some View {
        let surface = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        AdaptiveStack(spacing: Space.s3) {
            plateBed
            texts
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Space.s3)
        .frame(maxWidth: .infinity, minHeight: Theme.minRowHeight, alignment: .leading)
        .background {
            surface.fill(Color.raised)
                .shadow(color: Color.shadowWarm.opacity(0.055), radius: Space.s1, y: 2)
                .overlay { surface.strokeBorder(Color.rule, lineWidth: 1) }
        }
        .padding(.vertical, Space.s1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Give the dish most of its inset without squeezing the title on narrow phones.
    private var plateBed: some View {
        plateView
            .scaleEffect(1.10)
            .padding(Space.s2)
            .background(Color.paper, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
    }

    @ViewBuilder
    private var plateView: some View {
        if let photo {
            RecipePhotoPlate(image: photo, size: plate)
        } else {
            PlateImage(recipe: match.recipe, size: plate)
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(verbatim: match.recipe.displayTitle)
                .font(.system(.title3, design: .serif, weight: .semibold))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            metaLine
            if let extra = extraText {
                Text(verbatim: extra.text)
                    .typeStyle(.footnote)
                    .fontWeight(.semibold)
                    .foregroundStyle(extra.isAccent ? Color.cobalt : Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !allergenWarning.isEmpty {
                AllergenWarningLine(allergens: allergenWarning)
            }
            ingredientStatus
        }
    }

    @ViewBuilder
    private var ingredientStatus: some View {
        if match.missing.isEmpty {
            // If the ingredient cut-outs would squeeze the status on a narrow
            // phone, keep the full-size text and use a single decorative glyph.
            ViewThatFits(in: .horizontal) {
                IngredientStack(match: match)
                Label {
                    Text("Hepsi var")
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .accessibilityHidden(true)
                }
                .typeStyle(.footnote)
                .fontWeight(.semibold)
                .foregroundStyle(Color.olive)
                .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            // Only the decorative artwork and +N scale limit here. The spoken
            // missing-ingredient line above keeps the full Dynamic Type size.
            IngredientStack(match: match)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }

    private var metaLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
            Image(systemName: "clock")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            RecipeFactLine(recipe: match.recipe)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var extraText: (text: String, isAccent: Bool)? {
        switch detail {
        case .standard:
            return nil
        case .missingName:
            guard let first = match.missing.first else { return nil }
            let count: Int = match.missingCount
            let base: String = String(appLocalized: "\(count) malzeme eksik")
            return (text: "\(base): \(first.localizedName)", isAccent: true)
        case .missingCount:
            guard match.missingCount > 0 else { return nil }
            let count: Int = match.missingCount
            return (text: String(appLocalized: "\(count) malzeme eksik"), isAccent: false)
        }
    }
}

/// "20 dk · kolay" (+ optional extra phrase) in `meta`, `inkSoft`; the extra can be `accent`.
struct RecipeFactLine: View {
    let recipe: Recipe
    var extra: (text: String, isAccent: Bool)? = nil
    var showsServings = false

    private var base: String {
        let minutes: Int = recipe.cookingTimeMinutes
        var parts: [String] = [String(appLocalized: "\(minutes) dk")]
        if showsServings {
            let servings: Int = recipe.servings
            parts.append(String(appLocalized: "\(servings) kişi"))
        }
        parts.append(recipe.difficulty.displayName.localizedKey.lowercased(with: AppLocale.locale))
        return parts.joined(separator: " · ")
    }

    var body: some View {
        line
            .typeStyle(.meta)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var line: Text {
        let head = Text(verbatim: base).foregroundStyle(Color.inkSoft)
        guard let extra else { return head }
        let tail = Text(verbatim: extra.text).foregroundStyle(extra.isAccent ? Color.accent : Color.inkSoft)
        return head + Text(verbatim: " · ").foregroundStyle(Color.inkSoft) + tail
    }
}

/// A user's own photo on a plate circle (custom recipes).
struct RecipePhotoPlate: View {
    let image: UIImage
    let size: Plate
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    init(image: UIImage, size: Plate) {
        self.image = image
        self.size = size
    }

    var body: some View {
        Group {
            if let diameter = size.diameter {
                let scaled = diameter * min(max(textScale, 1), Plate.maxScale)
                photo.frame(width: scaled, height: scaled)
            } else {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { photo }
            }
        }
        .accessibilityHidden(true)
    }

    private var photo: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .clipShape(Circle())
    }
}

// MARK: - Rail item

/// Rail item (Home, ingredient guide): plate, category kicker, title, fact line, match. No card.
struct RecipeCard: View {
    let match: RecipeMatch
    var width: CGFloat = 228
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            PlateImage(recipe: match.recipe, size: .l)
                .padding(.bottom, Space.s1)
            CategoryTag(category: match.recipe.category)
            Text(verbatim: match.recipe.displayTitle)
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2, reservesSpace: true)
            RecipeFactLine(recipe: match.recipe)
            MatchMark(match: match, style: .inline)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Region name as a small kicker word ("EGE"). No emoji, no capsule.
struct RegionBadge: View {
    let region: CuisineRegion

    var body: some View {
        Kicker(region.displayName.localizedKey)
            .accessibilityLabel("\(region.displayName.localizedKey) mutfağı")
    }
}

/// Category name as a kicker word in the category's print tone (SYSTEM.md §1.2).
struct CategoryTag: View {
    let category: RecipeCategory

    var body: some View {
        Kicker(category.displayName.localizedKey, color: category.tint)
    }
}

// MARK: - Home hero

/// Home masthead content: headline kicker, dish title in Archivo, plate, and kitchen numbers as a
/// typographic line. No artwork overlay, scrim or capsules.
struct HomeHeroCard: View {
    let headline: String
    let recipe: Recipe?
    let ready: Int
    let oneAway: Int
    let pantryCount: Int

    var body: some View {
        AdaptiveStack(spacing: Space.s4) {
            VStack(alignment: .leading, spacing: Space.s2) {
                Kicker(headline)
                if let recipe {
                    Text(verbatim: recipe.displayTitle)
                        .typeStyle(.display)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: Space.s1) {
                    HeroStat(value: ready, label: String(appLocalized: "hazır tarif"))
                    HeroStat(value: oneAway, label: String(appLocalized: "1 malzeme uzakta"))
                    HeroStat(value: pantryCount, label: String(appLocalized: "ürün dolabında"))
                }
                .padding(.top, Space.s2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let recipe {
                PlateImage(recipe: recipe, size: .l)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HeroStat: View {
    let value: Int
    let label: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: "\(value)")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.ink)
            Text(verbatim: label)
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Waiting item

/// Ingredient waiting in the pantry (SYSTEM.md §5.4 PantryRow pattern): plate, name, and how long
/// it has waited as a word + numeral, `accent` past a week, `mustard` from five days.
struct WaitingItemRow: View {
    let item: InventoryItem
    let days: Int

    private var tone: Color {
        switch days {
        case 7...: return .accent
        case 5..<7: return .mustard
        default: return .inkSoft
        }
    }

    private var note: String {
        switch days {
        case 7...: return String(appLocalized: "hemen kullan")
        case 5..<7: return String(appLocalized: "bu hafta")
        default: return String(appLocalized: "taze")
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(ingredient: item.normalizedName, size: .s)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(verbatim: IngredientNames.displayStored(item.displayName))
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                Text(verbatim: note)
                    .typeStyle(.meta)
                    .foregroundStyle(tone)
            }
            Spacer(minLength: Space.s2)
            Text("\(days) gün")
                .typeStyle(.numeralS)
                .foregroundStyle(tone)
        }
        .padding(.vertical, Theme.rowPadding)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(IngredientNames.displayStored(item.displayName)), \(days) gündür dolabında")
    }
}


/// "⚠ Gluten, Süt içerir" in accent: marks a recipe that conflicts with the user's allergies
/// where it is still listed (search), so cooking for guests stays possible.
struct AllergenWarningLine: View {
    let allergens: Set<Allergen>

    private var names: String {
        allergens.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
    }

    var body: some View {
        Label {
            Text("\(names) içerir")
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .typeStyle(.meta)
        .foregroundStyle(Color.accent)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(Text("Alerjen uyarısı: \(names) içerir"))
        .accessibilityIdentifier("recipe_allergen_warning")
    }
}
