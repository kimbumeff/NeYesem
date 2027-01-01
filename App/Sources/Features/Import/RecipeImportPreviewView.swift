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
            VStack(spacing: 0) {
                Rule(.hair)
                if let problem = library.userMessage {
                    Text(verbatim: problem).foregroundStyle(Color.accent).screenMargin()
                }
                Button("Tariflerime kaydet", action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("import_save")
                    .screenMargin()
                    .padding(.vertical, Space.s4)
            }
            .background(Color.paper.ignoresSafeArea())
            .readableContentWidth()
        }
    }

    // MARK: Sections

    private var sourceSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s1) {
                Kicker(
                    imported.method == .localNote ? String(appLocalized: "Cihazda okundu") :
                    imported.method == .structuredData
                        ? String(appLocalized: "Tarif sitesinden okundu")
                        : String(appLocalized: "AI ile düzenlendi"),
                    color: imported.method == .ai ? .cobalt : .olive
                )
                Text(sourceDetail)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Space.s1)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_source")
        }
    }

    private var sourceDetail: String {
        let check: String = String(appLocalized: "Kaydetmeden önce miktarlara ve adımlara bir göz at.")
        guard let host: String = imported.sourceHost else { return check }
        return String(appLocalized: "Kaynak: \(host). \(check)")
    }

    private var allergySection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s1) {
                Kicker(String(appLocalized: "Alerjen uyarısı"), color: .accent)
                ForEach(allergyConflicts, id: \.allergen) { conflict in
                    Text("\(conflict.allergen.displayName.localizedKey): \(conflict.ingredients.joined(separator: ", "))")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.ink)
                }
                Text("Bu malzemeleri değiştirebilir ya da çıkarabilirsin.")
                    .typeStyle(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(.vertical, Space.s1)
            .padding(.leading, Space.s3)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Color.accent)
                    .frame(width: Rule.heavyWidth)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_allergy_warning")
        }
    }

    private var basicsSection: some View {
        Section("Tarif") {
            TextField("Tarifin adı", text: $draft.title)
                .typeStyle(.rowTitle)
                .accessibilityIdentifier("import_title")
            TextField("Kısa açıklama (isteğe bağlı)", text: $draft.summary, axis: .vertical)
                .lineLimit(2...4)
        }
    }

    private var timeValue: String {
        let timeMinutes: Int = draft.cookingTimeMinutes
        return String(appLocalized: "\(timeMinutes) dk")
    }

    private var servingsValue: String {
        let servingCount: Int = draft.servings
        return String(appLocalized: "\(servingCount) kişilik")
    }

    private var detailsSection: some View {
        Section("Detaylar") {
            Picker("Kategori", selection: $draft.category) {
                ForEach(RecipeCategory.allCases, id: \.self) { category in
                    Text(category.displayName.localizedKey).tag(category)
                }
            }
            Stepper(value: $draft.cookingTimeMinutes, in: CustomRecipeDraft.timeRange, step: 5) {
                LabeledContent("Süre", value: timeValue)
            }
            Stepper(value: $draft.servings, in: CustomRecipeDraft.servingsRange) {
                LabeledContent("Porsiyon", value: servingsValue)
            }
            ChoiceSegments(
                Difficulty.allCases.map { ChoiceSegments<Difficulty>.Option(value: $0, title: $0.displayName.localizedKey) },
                selection: $draft.difficulty,
                identifier: "difficulty_picker"
            )
            .accessibilityLabel(Text("Zorluk"))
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
                Label("Malzeme ekle", systemImage: "plus")
                    .foregroundStyle(Color.cobalt)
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
                Label("Adım ekle", systemImage: "plus")
                    .foregroundStyle(Color.cobalt)
            }
        } header: {
            Text("Adımlar (\(draft.steps.count))")
        }
    }

    private var issuesSection: some View {
        Section {
            ForEach(draft.issues, id: \.self) { issue in
                Label(issue.message, systemImage: "exclamationmark.circle")
                    .foregroundStyle(Color.accent)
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
        let prose = ([draft.title, draft.summary] + draft.steps.map(\.instruction)).joined(separator: "\n")
        for allergen in AllergyGuard.allergens(inText: prose).intersection(avoided) {
            found[allergen, default: []].append(String(appLocalized: "Tarif"))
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
        guard library.saveCustomRecipe(recipe) else { return }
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
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(spacing: Space.s2) {
                PlateImage(ingredient: normalizedName, size: .xs)
                TextField("Malzeme (ör. domates)", text: $ingredient.name)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("import_ingredient_name")
            }
            HStack(spacing: Space.s2) {
                TextField("Miktar", text: $ingredient.amount)
                    .keyboardType(.decimalPad)
                    .frame(width: 80)
                    .padding(.horizontal, Space.s3)
                    .padding(.vertical, Space.s2)
                    .background(Color.raised, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).strokeBorder(Color.ruleStrong, lineWidth: 1))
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
                    .typeStyle(.caption)
                    .tint(Color.cobalt)
            }
            // Several controls share one Form row: keep taps on the tapped control only.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, Space.s1)
    }
}

private struct ImportStepRow: View {
    let number: Int
    @Binding var step: CustomRecipeDraft.Step

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
            Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s2) {
                TextField("Adım \(number)", text: $step.instruction, axis: .vertical)
                    .lineLimit(1...8)
                    .accessibilityLabel("Adım \(number)")
                    .accessibilityIdentifier("import_step")
                if let minutes = step.timerMinutes, minutes > 0 {
                    Label("Zamanlayıcı: \(minutes) dk", systemImage: "timer")
                        .typeStyle(.caption)
                        .foregroundStyle(Color.cobalt)
                }
            }
        }
        .padding(.vertical, Space.s1)
    }
}
