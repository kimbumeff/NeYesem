import NeYesemCore
import SwiftUI

struct RecipeDetailView: View {
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe
    @State private var isCooking = false
    @State private var addedMessage: String?
    @State private var isConfirmingRemoval = false
    @Environment(\.dismiss) private var dismiss

    private var match: RecipeMatch { store.match(for: recipe) }
    private var allergenConflicts: Set<Allergen> {
        AllergyGuard.allergens(in: recipe).intersection(store.preferences.allergies)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if !allergenConflicts.isEmpty { allergenWarning }
                ingredientsSection
                stepsSection
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .paperBackground()
        .navigationTitle(recipe.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.toggleFavorite(recipe)
                } label: {
                    Image(systemName: store.isFavorite(recipe) ? "heart.fill" : "heart")
                        .foregroundStyle(store.isFavorite(recipe) ? Color.tomato : Color.ink)
                        .contentTransition(.symbolEffect(.replace))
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
        .alert(
            addedMessage ?? "",
            isPresented: Binding(get: { addedMessage != nil }, set: { if !$0 { addedMessage = nil } })
        ) {
            Button("Tamam", role: .cancel) {}
        }
    }

    private var startCookingButton: some View {
        Button {
            isCooking = true
        } label: {
            Label("Pişirmeye başla", systemImage: "flame")
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
        .accessibilityIdentifier("start_cooking")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let name = Illustration.recipe(recipe) {
                IllustrationTile(name: name, cornerRadius: Theme.cornerRadius)
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                    .padding(.bottom, 4)
            }
            HStack(spacing: 10) {
                if Illustration.recipe(recipe) == nil {
                    RecipeThumbnail(recipe: recipe, size: 32)
                }
                Text(recipe.category.displayName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.inkSoft)
                if recipe.isAiGenerated {
                    Text("· AI tarifi")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.amber)
                }
            }
            Text(recipe.title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(recipe.summary)
                .font(.body)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 0) {
                stat("\(recipe.cookingTimeMinutes) dk", "Süre")
                Divider().frame(height: 34).overlay(Color.rule)
                stat("\(recipe.servings) kişi", "Porsiyon")
                Divider().frame(height: 34).overlay(Color.rule)
                stat(recipe.difficulty.displayName, "Zorluk")
            }
            .padding(.vertical, 12)
            .cardSurface()
            .padding(.top, 4)
            if !recipe.dietaryTags.isEmpty {
                HStack(spacing: 8) {
                    ForEach(recipe.dietaryTags, id: \.self) { TagChip(text: $0.displayName) }
                }
            }
        }
        .padding(.top, 4)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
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
        .background(Color.tomato.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func substitutionText(_ item: AllergenSubstitution) -> String {
        let name = TextNormalizer.capitalizedTurkish(item.ingredient)
        if let alternative = item.alternative {
            return "\(name) yerine \(alternative) kullanabilirsin."
        }
        return "\(name) isteğe bağlı; koymadan yapabilirsin."
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Malzemeler", trailing: match.summaryText)
            VStack(spacing: 0) {
                ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
                    if index > 0 { Divider().overlay(Color.rule).padding(.leading, 48) }
                    IngredientRow(ingredient: ingredient, state: state(of: ingredient))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                }
            }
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

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Hazırlanışı", trailing: "\(recipe.steps.count) adım")
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("\(index + 1)")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.tomato)
                            .frame(width: 28, height: 28)
                            .background(Color.tomato.opacity(0.1), in: Circle())
                            .alignmentGuide(.firstTextBaseline) { $0[.firstTextBaseline] }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(step.instruction)
                                .foregroundStyle(Color.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            if let seconds = step.timerSeconds {
                                Label("\(max(1, seconds / 60)) dk", systemImage: "timer")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.inkSoft)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    private func state(of ingredient: RecipeIngredient) -> IngredientRow.Availability {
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

struct IngredientRow: View {
    enum Availability { case owned, missing, optional, assumed }

    let ingredient: RecipeIngredient
    let state: Availability

    var body: some View {
        HStack(spacing: 12) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(ingredient.displayName)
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
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityState)
    }

    @ViewBuilder
    private var icon: some View {
        Group {
            switch state {
            case .owned:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.olive)
            case .missing:
                Image(systemName: "circle").foregroundStyle(Color.tomato)
            case .optional:
                Image(systemName: "circle.dashed").foregroundStyle(Color.inkSoft)
            case .assumed:
                Image(systemName: "drop.circle").foregroundStyle(Color.inkSoft)
            }
        }
        .font(.system(size: 20))
        .frame(width: 22)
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
