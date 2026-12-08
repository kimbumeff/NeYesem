import NeYesemCore
import os
import PhotosUI
import SwiftUI
import UIKit

/// Create or edit a self-written recipe. Saved recipes show up in "Tariflerim" and open in
/// `RecipeDetailView` like any other recipe (matching, cooking mode, shopping list).
struct CustomRecipeEditor: View {
    @Environment(RecipeLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    private let original: Recipe?
    /// Starting point, to know whether a swipe-down would throw away edits.
    private let initialDraft: CustomRecipeDraft
    @State private var draft: CustomRecipeDraft
    @State private var showsIssues = false
    @State private var stepsEditMode: EditMode = .inactive

    @State private var photoItem: PhotosPickerItem?
    /// New JPEG picked in this session; `nil` keeps the stored photo.
    @State private var photoData: Data?
    @State private var previewImage: UIImage?
    @State private var removesPhoto = false
    @State private var isLoadingPhoto = false

    private static let logger = Logger(subsystem: "com.neyesem.app", category: "CustomRecipeEditor")

    init(recipe: Recipe?) {
        let start = recipe.map { CustomRecipeDraft(recipe: $0) } ?? CustomRecipeDraft()
        original = recipe
        initialDraft = start
        _draft = State(initialValue: start)
    }

    private var isEditing: Bool { original != nil }

    var body: some View {
        NavigationStack {
            Form {
                photoSection
                basicsSection
                detailsSection
                ingredientsSection
                stepsSection
                if showsIssues && !draft.issues.isEmpty {
                    issuesSection
                }
            }
            .environment(\.editMode, $stepsEditMode)
            .readableContentWidth()
            .paperBackground()
            .navigationTitle(isEditing ? "Tarifi düzenle" : "Yeni tarif")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .disabled(isLoadingPhoto)
                        .accessibilityIdentifier("custom_recipe_save")
                }
            }
            .onAppear {
                if let original, previewImage == nil {
                    previewImage = library.photo(for: original)
                }
            }
            .onChange(of: photoItem) { _, item in
                Task { await loadPhoto(item) }
            }
        }
        .interactiveDismissDisabled(draft != initialDraft || photoData != nil)
    }

    // MARK: Sections

    private var photoSection: some View {
        Section {
            VStack(spacing: 12) {
                Group {
                    if let previewImage, !removesPhoto {
                        Color.well
                            .overlay {
                                Image(uiImage: previewImage)
                                    .resizable()
                                    .scaledToFill()
                            }
                    } else {
                        CategoryArtwork(category: draft.category, cornerRadius: 0, emojiSize: 56)
                    }
                }
                .frame(height: 170)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
                .overlay {
                    if isLoadingPhoto { ProgressView() }
                }
                .accessibilityHidden(true)

                HStack(spacing: 12) {
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label(hasPhoto ? "Fotoğrafı değiştir" : "Fotoğraf seç", systemImage: "photo.on.rectangle")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    }
                    .accessibilityIdentifier("custom_recipe_photo")
                    if hasPhoto {
                        Spacer()
                        Button("Kaldır", role: .destructive) {
                            removesPhoto = true
                            photoData = nil
                            photoItem = nil
                        }
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    }
                }
                .buttonStyle(.borderless)
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        } footer: {
            Text("Fotoğraf yalnızca bu cihazda saklanır.")
        }
    }

    private var hasPhoto: Bool { previewImage != nil && !removesPhoto }

    private var basicsSection: some View {
        Section("Tarif") {
            TextField("Tarifin adı", text: $draft.title)
                .font(.system(.headline, design: .serif, weight: .bold))
                .accessibilityIdentifier("custom_recipe_title")
            TextField("Kısa açıklama (isteğe bağlı)", text: $draft.summary, axis: .vertical)
                .lineLimit(2...4)
                .accessibilityIdentifier("custom_recipe_summary")
        }
    }

    private var detailsSection: some View {
        Section("Detaylar") {
            Picker("Kategori", selection: $draft.category) {
                ForEach(RecipeCategory.allCases, id: \.self) { category in
                    Text("\(category.emoji) \(category.displayName.localizedKey)").tag(category)
                }
            }
            Stepper(value: $draft.cookingTimeMinutes, in: CustomRecipeDraft.timeRange, step: 5) {
                LabeledContent("Süre", value: String(localized: "\(Int(draft.cookingTimeMinutes)) dk"))
            }
            Stepper(value: $draft.servings, in: CustomRecipeDraft.servingsRange) {
                LabeledContent("Porsiyon", value: String(localized: "\(Int(draft.servings)) kişilik"))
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
                IngredientDraftRow(ingredient: $ingredient)
            }
            .onDelete { offsets in
                draft.ingredients.remove(atOffsets: offsets)
            }
            Button {
                withAnimation { draft.ingredients.append(CustomRecipeDraft.Ingredient()) }
            } label: {
                Label("Malzeme ekle", systemImage: "plus.circle.fill")
            }
            .accessibilityIdentifier("custom_recipe_add_ingredient")
        } header: {
            Text("Malzemeler")
        } footer: {
            Text("Malzeme adlarını sade yaz (ör. \"domates\"), dolabınla eşleşsin. Miktar boş kalabilir.")
        }
    }

    private var stepsSection: some View {
        Section {
            ForEach($draft.steps) { $step in
                StepDraftRow(number: stepNumber(step.id), step: $step)
            }
            .onDelete { offsets in
                draft.steps.remove(atOffsets: offsets)
            }
            .onMove { source, destination in
                draft.steps.move(fromOffsets: source, toOffset: destination)
            }
            Button {
                withAnimation { draft.steps.append(CustomRecipeDraft.Step()) }
            } label: {
                Label("Adım ekle", systemImage: "plus.circle.fill")
            }
            .accessibilityIdentifier("custom_recipe_add_step")
        } header: {
            HStack {
                Text("Adımlar")
                Spacer()
                if draft.steps.count > 1 {
                    Button(stepsEditMode.isEditing ? "Bitti" : "Sırala") {
                        withAnimation { stepsEditMode = stepsEditMode.isEditing ? .inactive : .active }
                    }
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .textCase(nil)
                }
            }
        }
    }

    private var issuesSection: some View {
        Section {
            ForEach(draft.issues, id: \.self) { issue in
                Label(issue.localizedMessage, systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(Color.tomato)
            }
        }
    }

    private func stepNumber(_ id: UUID) -> Int {
        (draft.steps.firstIndex { $0.id == id } ?? 0) + 1
    }

    // MARK: Actions

    private func save() {
        guard let recipe = draft.makeRecipe() else {
            withAnimation { showsIssues = true }
            return
        }
        library.saveCustomRecipe(recipe, photo: photoData, removePhoto: removesPhoto && photoData == nil)
        dismiss()
    }

    @MainActor
    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            let compressed = await ImageCompressor.jpegData(fromImageData: [data])
            guard let jpeg = compressed.first else {
                library.userMessage = String(localized: "Bu fotoğraf okunamadı. Başka bir fotoğraf dene.")
                return
            }
            photoData = jpeg
            previewImage = UIImage(data: jpeg)
            removesPhoto = false
        } catch {
            Self.logger.error("Photo load failed: \(String(describing: error), privacy: .public)")
            library.userMessage = String(localized: "Fotoğraf yüklenemedi. Lütfen tekrar dene.")
        }
    }
}

// MARK: - Rows

private struct IngredientDraftRow: View {
    @Binding var ingredient: CustomRecipeDraft.Ingredient

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Malzeme (ör. domates)", text: $ingredient.name)
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier("custom_recipe_ingredient_name")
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

private struct StepDraftRow: View {
    let number: Int
    @Binding var step: CustomRecipeDraft.Step

    private var timerBinding: Binding<Int> {
        Binding(
            get: { step.timerMinutes ?? 0 },
            set: { step.timerMinutes = $0 > 0 ? $0 : nil }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Text("\(number)")
                    .font(.system(.subheadline, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .frame(width: 26, height: 26)
                    .background(Color.tomato, in: Circle())
                    .accessibilityHidden(true)
                TextField("Adım \(number)", text: $step.instruction, axis: .vertical)
                    .lineLimit(1...6)
                    .accessibilityLabel("Adım \(number)")
                    .accessibilityIdentifier("custom_recipe_step")
            }
            Stepper(value: timerBinding, in: 0...240) {
                Label(
                    step.timerMinutes.map { (minutes: Int) in String(localized: "Zamanlayıcı: \(minutes) dk") } ?? String(localized: "Zamanlayıcı yok"),
                    systemImage: "timer"
                )
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(step.timerMinutes == nil ? Color.inkSoft : Color.saffron)
            }
        }
        .padding(.vertical, 4)
    }
}

extension CustomRecipeDraft.Issue {
    /// `message` from the catalog. NeYesemCore stays Turkish, so its texts are the catalog keys;
    /// the one with an argument is rebuilt here so its key keeps a format specifier.
    var localizedMessage: String {
        if case let .invalidAmount(ingredient) = self {
            let name: String = ingredient
            return String(localized: "\"\(name)\" için miktar sayı olmalı.")
        }
        return message.localizedKey
    }
}
