import NeYesemCore
import SwiftUI

struct RecipeDetailView: View {
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe
    @State private var isCooking = false
    @State private var addedMessage: String?

    private var match: RecipeMatch { store.match(for: recipe) }
    private var allergenConflicts: Set<Allergen> {
        AllergyGuard.allergens(in: recipe).intersection(store.preferences.allergies)
    }

    var body: some View {
        List {
            header
            if !allergenConflicts.isEmpty {
                Section {
                    Label(
                        "Bu tarif alerjen listendeki şunları içeriyor: "
                            + allergenConflicts.map(\.displayName).sorted().joined(separator: ", "),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.red)
                }
            }
            ingredientsSection
            stepsSection
        }
        .navigationTitle(recipe.title)
        .navigationBarTitleDisplayMode(.large)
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
            Label("Pişirmeye Başla", systemImage: "flame.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .padding()
        .background(.bar)
        .accessibilityIdentifier("start_cooking")
    }

    private var header: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text(recipe.summary)
                    .foregroundStyle(.secondary)
                HStack(spacing: 16) {
                    Label("\(recipe.cookingTimeMinutes) dk", systemImage: "clock")
                    Label("\(recipe.servings) kişilik", systemImage: "person.2")
                    Label(recipe.difficulty.displayName, systemImage: "chart.bar")
                }
                .font(.subheadline)
                if !recipe.dietaryTags.isEmpty {
                    HStack { ForEach(recipe.dietaryTags, id: \.self) { TagChip(text: $0.displayName) } }
                }
                if recipe.isAiGenerated {
                    Label("AI tarafından oluşturuldu", systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var ingredientsSection: some View {
        Section {
            ForEach(recipe.ingredients, id: \.self) { ingredient in
                IngredientRow(ingredient: ingredient, state: state(of: ingredient))
            }
            if !match.missing.isEmpty {
                Button {
                    let added = store.addMissingToShopping(match)
                    addedMessage = added > 0
                        ? "\(added) malzeme alışveriş listene eklendi."
                        : "Eksik malzemeler zaten alışveriş listende."
                } label: {
                    Label("Eksikleri alışveriş listesine ekle (\(match.missingCount))", systemImage: "cart.badge.plus")
                }
                .accessibilityIdentifier("add_missing_to_shopping")
            }
        } header: {
            Text("Malzemeler")
        } footer: {
            Text(match.summaryText)
        }
    }

    private var stepsSection: some View {
        Section("Hazırlanışı") {
            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 24)
                    Text(step.instruction)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func state(of ingredient: RecipeIngredient) -> IngredientRow.Availability {
        if ingredient.isOptional { return .optional }
        if ingredient.name == "su" { return .assumed }
        return match.isOwned(ingredient) ? .owned : .missing
    }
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
                if !ingredient.alternatives.isEmpty {
                    Text("ya da " + ingredient.alternatives.map(TextNormalizer.capitalizedTurkish).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let amount = ingredient.amountText {
                Text(amount)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityState)
    }

    @ViewBuilder
    private var icon: some View {
        switch state {
        case .owned:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .missing:
            Image(systemName: "cart.circle").foregroundStyle(.orange)
        case .optional:
            Image(systemName: "circle.dashed").foregroundStyle(.secondary)
        case .assumed:
            Image(systemName: "drop.circle").foregroundStyle(.blue)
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
