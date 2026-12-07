import NeYesemCore
import SwiftUI

struct RecipeDetailView: View {
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe
    @State private var isCooking = false
    @State private var addedMessage: String?
    @State private var isConfirmingRemoval = false
    @Environment(\.dismiss) private var dismiss

    private static let heroHeight: CGFloat = 320

    private var match: RecipeMatch { store.match(for: recipe) }
    private var allergenConflicts: Set<Allergen> {
        AllergyGuard.allergens(in: recipe).intersection(store.preferences.allergies)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                StretchyHeader(height: Self.heroHeight) {
                    RecipeArtwork(recipe: recipe, cornerRadius: 0, emojiSize: 120)
                }
                .overlay(alignment: .bottomLeading) { heroTitle }
                content
            }
        }
        .paperBackground()
        .navigationTitle(recipe.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .confirmationDialog("Bu tarif silinsin mi?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                store.removeSavedRecipe(recipe)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .safeAreaInset(edge: .bottom) {
            if !recipe.steps.isEmpty { startCookingButton }
        }
        .fullScreenCover(isPresented: $isCooking) {
            CookingModeView(recipe: recipe)
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: store.isFavorite(recipe))
        .alert(
            addedMessage ?? "",
            isPresented: Binding(get: { addedMessage != nil }, set: { if !$0 { addedMessage = nil } })
        ) {
            Button("Tamam", role: .cancel) {}
        }
    }

    /// The scrolling body: a paper "sheet" that overlaps the hero with rounded top corners.
    private var content: some View {
        VStack(alignment: .leading, spacing: 28) {
            overview
            if !allergenConflicts.isEmpty { allergenWarning }
            ingredientsSection
            stepsSection
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(Color.paper)
                .shadow(color: Color.shadowTint.opacity(0.12), radius: 12, x: 0, y: -4)
        )
        .padding(.top, -28)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                store.toggleFavorite(recipe)
            } label: {
                Image(systemName: store.isFavorite(recipe) ? "heart.fill" : "heart")
                    .foregroundStyle(store.isFavorite(recipe) ? Color.tomato : Color.ink)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: store.isFavorite(recipe))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(store.isFavorite(recipe) ? "Favorilerden çıkar" : "Favorilere ekle")
            .accessibilityIdentifier("favorite_toggle")
        }
        if store.isSaved(recipe) {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Kayıtlı tariflerimden sil", role: .destructive) {
                        isConfirmingRemoval = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.ink)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Diğer seçenekler")
            }
        }
    }

    private var startCookingButton: some View {
        Button {
            isCooking = true
        } label: {
            Label("Pişirmeye başla", systemImage: "flame.fill")
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.paper.opacity(0), Color.paper.opacity(0.92), Color.paper],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
        .accessibilityIdentifier("start_cooking")
    }

    // MARK: Header

    /// Category and title in white over a dark scrim at the bottom of the artwork.
    private var heroTitle: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                CategoryTag(category: recipe.category)
                if recipe.isAiGenerated {
                    Label("AI tarifi", systemImage: "sparkles")
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.plum, in: Capsule())
                }
            }
            Text(recipe.title)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .foregroundStyle(Color.white)
                .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .padding(.bottom, 46)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.7)],
                           startPoint: .top, endPoint: .bottom)
        )
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(recipe.summary)
                .font(.body)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                StatTile(symbol: "clock.fill", value: "\(recipe.cookingTimeMinutes) dk", label: "Süre", tint: .saffron)
                StatTile(symbol: "person.2.fill", value: "\(recipe.servings) kişi", label: "Porsiyon", tint: .olive)
                StatTile(symbol: recipe.difficulty.symbolName, value: recipe.difficulty.displayName,
                         label: "Zorluk", tint: recipe.difficulty.tint)
            }
            if !recipe.dietaryTags.isEmpty {
                HStack(spacing: 8) {
                    ForEach(recipe.dietaryTags, id: \.self) { TagChip(text: $0.displayName) }
                }
            }
        }
    }

    private var allergenWarning: some View {
        let substitutions = AllergyGuard.substitutions(in: recipe, avoiding: store.preferences.allergies)
        return VStack(alignment: .leading, spacing: 8) {
            Label(
                "Alerjen listendekileri içeriyor: "
                    + allergenConflicts.map(\.displayName).sorted().joined(separator: ", "),
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.subheadline.weight(.semibold))
            ForEach(substitutions, id: \.self) { item in
                Text(substitutionText(item))
                    .font(.subheadline)
            }
        }
        .foregroundStyle(Color.tomato)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tomato.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.tomato.opacity(0.25), lineWidth: 1)
        )
    }

    private func substitutionText(_ item: AllergenSubstitution) -> String {
        let name = TextNormalizer.capitalizedTurkish(item.ingredient)
        if let alternative = item.alternative {
            return "\(name) yerine \(alternative) kullanabilirsin."
        }
        return "\(name) isteğe bağlı; koymadan yapabilirsin."
    }

    // MARK: Ingredients

    private var ingredientsSection: some View {
        let match = self.match
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Malzemeler", trailing: match.summaryText, symbol: "basket.fill", tint: .olive)
            PantryProgressBar(owned: match.ownedCount, total: match.ownedCount + match.missingCount)
            VStack(spacing: 0) {
                ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
                    if index > 0 { Divider().overlay(Color.rule).padding(.leading, 68) }
                    IngredientRow(ingredient: ingredient, state: state(of: ingredient, in: match))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                }
            }
            .padding(.vertical, 4)
            .cardSurface()
            if !match.missing.isEmpty {
                Button {
                    let added = store.addMissingToShopping(match)
                    addedMessage = added > 0
                        ? "\(added) malzeme alışveriş listene eklendi."
                        : "Eksik malzemeler zaten alışveriş listende."
                } label: {
                    Label("Eksikleri listeye ekle (\(match.missingCount))", systemImage: "cart.badge.plus")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("add_missing_to_shopping")
            }
        }
    }

    // MARK: Steps

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Hazırlanışı", trailing: "\(recipe.steps.count) adım",
                           symbol: "list.number", tint: .tomato)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    StepPreviewRow(number: index + 1, step: step, isLast: index == recipe.steps.count - 1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    private func state(of ingredient: RecipeIngredient, in match: RecipeMatch) -> IngredientRow.Availability {
        if ingredient.isOptional { return .optional }
        if match.isOwned(ingredient) { return .owned }
        // Water and salt are assumed in every kitchen (RecipeMatcher.alwaysAvailable).
        let name = TextNormalizer.normalizeIngredient(ingredient.name)
        return Self.assumedNames.contains(name) ? .assumed : .missing
    }
}

extension RecipeDetailView {
    static let assumedNames: Set<String> = Set(RecipeMatcher().alwaysAvailable.map(TextNormalizer.normalizeIngredient))
}

// MARK: - Pieces

/// Header that grows when pulled down and drifts slower than the content when scrolled up.
private struct StretchyHeader<Content: View>: View {
    let height: CGFloat
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Resting position in the scroll view, captured on first layout (depends on bar insets).
    @State private var restingMinY: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let minY = proxy.frame(in: .scrollView).minY
            let delta = minY - (restingMinY ?? minY)
            let stretch = max(delta, 0)
            let parallax = reduceMotion ? 0 : max(-delta, 0) * 0.35
            content
                .frame(width: proxy.size.width, height: height + stretch)
                .clipped()
                .offset(y: -stretch + parallax)
                .onAppear {
                    if restingMinY == nil { restingMinY = minY }
                }
        }
        .frame(height: height)
    }
}

private struct StatTile: View {
    let symbol: String
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 34, height: 34)
                .background(tint, in: Circle())
            Text(value)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// "5 / 7 malzeme dolabında" as an olive bar.
private struct PantryProgressBar: View {
    let owned: Int
    let total: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFilled = false

    private var fraction: CGFloat { total == 0 ? 1 : CGFloat(owned) / CGFloat(total) }

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.well)
                    Capsule()
                        .fill(LinearGradient(colors: [Color.olive.opacity(0.75), Color.olive],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * (isFilled ? fraction : 0))
                }
            }
            .frame(height: 8)
            Text("\(owned)/\(total)")
                .font(.system(.footnote, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.olive)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.8, dampingFraction: 0.85).delay(0.15)) {
                isFilled = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total) malzemeden \(owned) tanesi dolabında")
    }
}

/// Numbered step with a connecting line to the next one.
private struct StepPreviewRow: View {
    let number: Int
    let step: RecipeStep
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Text("\(number)")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .frame(width: 30, height: 30)
                    .background(Theme.tomatoGradient, in: Circle())
                if !isLast {
                    Rectangle()
                        .fill(Color.tomato.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(step.instruction)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                if let seconds = step.timerSeconds {
                    MetaPill(symbol: "timer", text: "\(max(1, seconds / 60)) dk", tint: .saffron)
                }
            }
            .padding(.bottom, isLast ? 0 : 18)
        }
        .accessibilityElement(children: .combine)
    }
}

struct IngredientRow: View {
    enum Availability { case owned, missing, optional, assumed }

    let ingredient: RecipeIngredient
    let state: Availability

    var body: some View {
        HStack(spacing: 12) {
            IngredientThumbnail(
                normalizedName: ingredient.name,
                category: CategoryGuesser.guess(ingredient.name),
                size: 42
            )
            .overlay(alignment: .bottomTrailing) { stateBadge.offset(x: 5, y: 5) }
            .opacity(state == .optional ? 0.7 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(ingredient.displayName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(state == .missing ? Color.tomato : Color.ink)
                if !ingredient.alternatives.isEmpty {
                    Text("ya da " + ingredient.alternatives.map(TextNormalizer.capitalizedTurkish).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            Spacer()
            if let amount = ingredient.amountText {
                Text(amount)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityState)
    }

    private var stateBadge: some View {
        Image(systemName: badgeSymbol)
            .font(.system(size: 10, weight: .heavy))
            .foregroundStyle(Color.white)
            .frame(width: 18, height: 18)
            .background(badgeColor, in: Circle())
            .overlay(Circle().strokeBorder(Color.card, lineWidth: 2))
            .accessibilityHidden(true)
    }

    private var badgeSymbol: String {
        switch state {
        case .owned: return "checkmark"
        case .missing: return "plus"
        case .optional: return "questionmark"
        case .assumed: return "drop.fill"
        }
    }

    private var badgeColor: Color {
        switch state {
        case .owned: return .olive
        case .missing: return .tomato
        case .optional: return .inkSoft
        case .assumed: return .saffron
        }
    }

    private var accessibilityState: String {
        switch state {
        case .owned: return "Dolabında var"
        case .missing: return "Eksik"
        case .optional: return "İsteğe bağlı"
        case .assumed: return "Mutfağında var sayılır"
        }
    }
}
