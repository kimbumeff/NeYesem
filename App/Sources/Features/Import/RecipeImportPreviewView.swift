import NeYesemCore
import SwiftUI

/// Editable preview of an imported recipe. Everything can be changed before "Tariflerime kaydet",
/// which stores it as a custom recipe in `RecipeLibrary`. Ingredients that contain one of the
/// user's allergens are called out at the top (the recipe is the user's own, so it is not hidden).
///
/// The caller owns the navigation: `onSaved` must pop this screen (RecipeImportView clears its
/// `navigationDestination(item:)`). The preview does not call `dismiss()` itself as well: popping
/// twice in one update can take the import screen down with it.
struct RecipeImportPreviewView: View {
    @Environment(RecipeLibrary.self) private var library
    @Environment(KitchenStore.self) private var store

    let imported: ImportedRecipe
    let onSaved: (Recipe) -> Void

    @State private var draft: CustomRecipeDraft
    @State private var showsIssues = false

    init(imported: ImportedRecipe, onSaved: @escaping (Recipe) -> Void) {
        self.imported = imported
        self.onSaved = onSaved
        _draft = State(initialValue: Self.makeDraft(from: imported))
    }

    var body: some View {
        Form {
            sourceSection
            if !allergyConflicts.isEmpty { allergySection }
            basicsSection
            detailsSection
            ingredientsSection
            stepsSection
            if showsIssues && !draft.issues.isEmpty { issuesSection }
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Önizleme")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button(action: save) {
                Label("Tariflerime kaydet", systemImage: "book.closed.fill")
            }
            .buttonStyle(PrimaryButtonStyle(color: .tomato))
            .accessibilityIdentifier("import_save")
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.paper.opacity(0.96).ignoresSafeArea())
            .readableContentWidth()
        }
    }

    // MARK: Sections

    private var sourceSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: imported.method == .structuredData ? "checkmark.seal.fill" : "sparkles")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .background(
                        imported.method == .structuredData ? Color.olive : Color.plum,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(imported.method == .structuredData ? "Tarif sitesinden okundu" : "AI ile düzenlendi")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text(sourceDetail)
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_source")
        }
    }

    private var sourceDetail: String {
        let check: String = String(localized: "Kaydetmeden önce miktarlara ve adımlara bir göz at.")
        guard let host: String = imported.sourceHost else { return check }
        return String(localized: "Kaynak: \(host). \(check)")
    }

    private var allergySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("Alerjen uyarısı", systemImage: "exclamationmark.shield.fill")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.tomato)
                ForEach(allergyConflicts, id: \.allergen) { conflict in
                    Text("\(conflict.allergen.displayName.localizedKey): \(conflict.ingredients.joined(separator: ", "))")
                        .font(.footnote)
                        .foregroundStyle(Color.ink)
                }
                Text("Bu malzemeleri değiştirebilir ya da çıkarabilirsin.")
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_allergy_warning")
        }
        .listRowBackground(Color.tomato.opacity(0.1))
    }

    private var basicsSection: some View {
        Section("Tarif") {
            TextField("Tarifin adı", text: $draft.title)
                .font(.system(.headline, design: .serif, weight: .bold))
                .accessibilityIdentifier("import_title")
            TextField("Kısa açıklama (isteğe bağlı)", text: $draft.summary, axis: .vertical)
                .lineLimit(2...4)
        }
    }

    private var timeValue: String {
        let timeMinutes: Int = draft.cookingTimeMinutes
        return String(localized: "\(timeMinutes) dk")
    }

    private var servingsValue: String {
        let servingCount: Int = draft.servings
        return String(localized: "\(servingCount) kişilik")
    }

    private var detailsSection: some View {
        Section("Detaylar") {
            Picker("Kategori", selection: $draft.category) {
                ForEach(RecipeCategory.allCases, id: \.self) { category in
                    Text("\(category.emoji) \(category.displayName.localizedKey)").tag(category)
                }
            }
            Stepper(value: $draft.cookingTimeMinutes, in: CustomRecipeDraft.timeRange, step: 5) {
                LabeledContent("Süre", value: timeValue)
            }
            Stepper(value: $draft.servings, in: CustomRecipeDraft.servingsRange) {
                LabeledContent("Porsiyon", value: servingsValue)
            }
            Picker("Zorluk", selection: $draft.difficulty) {
                ForEach(Difficulty.allCases, id: \.self) { difficulty in
                    Text(difficulty.displayName.localizedKey).tag(difficulty)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var ingredientsSection: some View {
        Section {
            ForEach($draft.ingredients) { $ingredient in
                ImportIngredientRow(ingredient: $ingredient)
            }
            .onDelete { offsets in draft.ingredients.remove(atOffsets: offsets) }
            Button {
                withAnimation { draft.ingredients.append(CustomRecipeDraft.Ingredient()) }
            } label: {
                Label("Malzeme ekle", systemImage: "plus.circle.fill")
            }
        } header: {
            Text("Malzemeler (\(draft.ingredients.count))")
        } footer: {
            Text("Adları sade tut (ör. \"domates\"), dolabınla eşleşsin.")
        }
    }

    private var stepsSection: some View {
        Section {
            ForEach($draft.steps) { $step in
                ImportStepRow(number: stepNumber(step.id), step: $step)
            }
            .onDelete { offsets in draft.steps.remove(atOffsets: offsets) }
            Button {
                withAnimation { draft.steps.append(CustomRecipeDraft.Step()) }
            } label: {
                Label("Adım ekle", systemImage: "plus.circle.fill")
            }
        } header: {
            Text("Adımlar (\(draft.steps.count))")
        }
    }

    private var issuesSection: some View {
        Section {
            ForEach(draft.issues, id: \.self) { issue in
                Label(issue.message, systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(Color.tomato)
            }
        }
    }

    private func stepNumber(_ id: UUID) -> Int {
        (draft.steps.firstIndex { $0.id == id } ?? 0) + 1
    }

    // MARK: Allergies

    private struct AllergyConflict {
        let allergen: Allergen
        let ingredients: [String]
    }

    private var allergyConflicts: [AllergyConflict] {
        let avoided = store.preferences.allergies
        guard !avoided.isEmpty else { return [] }
        var found: [Allergen: [String]] = [:]
        for ingredient in draft.ingredients {
            let name = ingredient.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            for allergen in AllergyGuard.allergens(inIngredientNamed: name).intersection(avoided) {
                found[allergen, default: []].append(name)
            }
        }
        return found
            .map { AllergyConflict(allergen: $0.key, ingredients: $0.value) }
            .sorted { $0.allergen.displayName < $1.allergen.displayName }
    }

    // MARK: Actions

    private func save() {
        guard let recipe = draft.makeRecipe() else {
            withAnimation { showsIssues = true }
            return
        }
        library.saveCustomRecipe(recipe)
        onSaved(recipe)
    }

    /// New custom recipe (never overwrites one), values clamped to what the editor accepts,
    /// and at least one empty row so there is something to edit.
    static func makeDraft(from imported: ImportedRecipe) -> CustomRecipeDraft {
        var draft = CustomRecipeDraft(recipe: imported.recipe)
        draft.recipeId = nil
        draft.cookingTimeMinutes = min(max(draft.cookingTimeMinutes, CustomRecipeDraft.timeRange.lowerBound),
                                       CustomRecipeDraft.timeRange.upperBound)
        draft.servings = min(max(draft.servings, CustomRecipeDraft.servingsRange.lowerBound),
                             CustomRecipeDraft.servingsRange.upperBound)
        if let host = imported.sourceHost, !draft.summary.contains(host) {
            let attribution = "Kaynak: \(host)"
            let room = CustomRecipeDraft.maxSummaryLength - attribution.count - 3
            let base = String(draft.summary.prefix(max(0, room))).trimmingCharacters(in: .whitespacesAndNewlines)
            draft.summary = base.isEmpty ? attribution : "\(base) (\(attribution))"
        }
        if draft.ingredients.isEmpty { draft.ingredients = [CustomRecipeDraft.Ingredient()] }
        if draft.steps.isEmpty { draft.steps = [CustomRecipeDraft.Step()] }
        return draft
    }
}

// MARK: - Rows

private struct ImportIngredientRow: View {
    @Binding var ingredient: CustomRecipeDraft.Ingredient

    private var normalizedName: String { TextNormalizer.normalizeIngredient(ingredient.name) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IngredientThumbnail(normalizedName: normalizedName, category: CategoryGuesser.guess(normalizedName), size: 30)
                TextField("Malzeme (ör. domates)", text: $ingredient.name)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("import_ingredient_name")
            }
            HStack(spacing: 10) {
                TextField("Miktar", text: $ingredient.amount)
                    .keyboardType(.decimalPad)
                    .frame(width: 80)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.well, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityLabel("Miktar")
                Picker("Birim", selection: $ingredient.unit) {
                    Text("Birim yok").tag(MeasureUnit?.none)
                    ForEach(MeasureUnit.allCases, id: \.self) { unit in
                        Text(unit.displayName.localizedKey).tag(MeasureUnit?.some(unit))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                Spacer(minLength: 0)
                Toggle("İsteğe bağlı", isOn: $ingredient.isOptional)
                    .toggleStyle(.button)
                    .font(.caption)
                    .tint(Color.olive)
            }
            // Several controls share one Form row: keep taps on the tapped control only.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

private struct ImportStepRow: View {
    let number: Int
    @Binding var step: CustomRecipeDraft.Step

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .frame(width: 26, height: 26)
                .background(Color.tomato, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                TextField("Adım \(number)", text: $step.instruction, axis: .vertical)
                    .lineLimit(1...8)
                    .accessibilityLabel("Adım \(number)")
                    .accessibilityIdentifier("import_step")
                if let minutes = step.timerMinutes, minutes > 0 {
                    Label("Zamanlayıcı: \(minutes) dk", systemImage: "timer")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.saffron)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
