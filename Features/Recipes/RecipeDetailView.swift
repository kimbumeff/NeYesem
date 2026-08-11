// Importers/Callers: Features/Recipes/RecipeDetailView.swift (used in RecipesView, AIChefView, MealPlanView)
// Affected API: SwiftUI, MealPlanViewModel
// Data Schemas: Recipe, RecipeIngredient, Difficulty, Category, NutritionInfo, DietTag, MealPlan, MealType
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    @EnvironmentObject var mealPlanViewModel: MealPlanViewModel
    @State private var showingShareSheet = false
    @State private var showingNotes = false
    @State private var showingAddToMealPlan = false
    @State private var notes = ""
    @State private var isFavorite = false

    // Favorites stored in UserDefaults
    private let favoritesKey = "favorite_recipes"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Image
                ZStack(alignment: .bottomLeading) {
                    if let imageName = recipe.imageName {
                        Image(imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 250)
                            .clipped()
                            .accessibilityLabel("\(recipe.title) fotoğrafı")
                            .accessibilityAddTraits(.isImage)
                    } else {
                        Rectangle()
                            .fill(AppColor.secondaryBackground.opacity(0.2))
                            .frame(height: 250)
                            .overlay(
                                Image(systemName: "photo")
                                    .font(AppFont.title2)
                                    .foregroundColor(AppColor.secondaryLabel)
                                    .accessibilityHidden(true) // Decorative placeholder
                            )
                    }

                    // Gradient overlay for text readability
                    LinearGradient(
                        gradient: Gradient(colors: [Color.black.opacity(0.6), Color.clear]),
                        startPoint: .bottom,
                        endPoint: .top
                    )
                }

                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    // Title and metadata
                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text(recipe.title)
                            .font(AppFont.title2)
                            .fontWeight(.bold)

                        HStack {
                            Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                            Spacer()
                            Label("\(recipe.servings) kişi", systemImage: "person.2")
                            Spacer()
                            Label(recipe.difficulty.rawValue, systemImage: "nosign")
                                .foregroundColor(getDifficultyColor(recipe.difficulty))
                        }
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)
                    }
                    .padding(.horizontal)
                    .accessibilityElement(children: .combine)

                    // Summary
                    Text(recipe.summary)
                        .font(AppFont.body)
                        .foregroundColor(AppColor.secondaryLabel)
                        .padding(.horizontal)
                        .accessibilityLabel("Özet: \(recipe.summary)")

                    // Tags section
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        // Diet tags
                        if !recipe.dietTags.isEmpty {
                            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                                Text("Diyet Etiketleri")
                                    .font(AppFont.headline)
                                    .accessibilityAddTraits(.isHeader)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: AppSpacing.small) {
                                        ForEach(recipe.dietTags, id: \.self) { tag in
                                            Text(tag.rawValue)
                                                .font(AppFont.subheadline)
                                                .padding(.horizontal, AppSpacing.medium)
                                                .padding(.vertical, AppSpacing.xSmall)
                                                .background(getTagColor(tag).opacity(0.2))
                                                .foregroundColor(getTagColor(tag))
                                                .cornerRadius(AppRadius.small)
                                                .accessibilityLabel("\(tag.rawValue) diyet etiketi")
                                        }
                                    }
                                }
                                .frame(height: 36)
                            }
                            .padding(.horizontal)
                        }

                        // Nutrition info
                        if let nutrition = recipe.nutrition {
                            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                                Text("Besin Değerleri (1 porsiyon)")
                                    .font(AppFont.headline)
                                    .accessibilityAddTraits(.isHeader)

                                VStack(alignment: .leading, spacing: AppSpacing.small) {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text("Kalori")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.calories) kcal")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                        Spacer()
                                        VStack(alignment: .leading) {
                                            Text("Protein")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.protein, specifier: "%.1f") g")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                        Spacer()
                                        VStack(alignment: .leading) {
                                            Text("Karbonhidrat")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.carbs, specifier: "%.1f") g")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                        Spacer()
                                        VStack(alignment: .leading) {
                                            Text("Yağ")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.fat, specifier: "%.1f") g")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                    }
                                    .padding(.horizontal)

                                    Divider()
                                        .background(AppColor.separator)

                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text("Lif")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.fiber, specifier: "%.1f") g")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                        Spacer()
                                        VStack(alignment: .leading) {
                                            Text("Şeker")
                                                .font(AppFont.caption1)
                                                .foregroundColor(AppColor.secondaryLabel)
                                            Text("\(nutrition.sugar, specifier: "%.1f") g")
                                                .font(AppFont.title3)
                                                .fontWeight(.bold)
                                        }
                                    }
                                    .padding(.horizontal)
                                }
                                .padding()
                                .background(AppColor.secondaryBackground)
                                .cornerRadius(AppRadius.medium)
                            }
                            .padding(.horizontal)
                        }

                        // Feasibility score
                        VStack(alignment: .leading, spacing: AppSpacing.medium) {
                            Text("Uygunluk Puanı")
                                .font(AppFont.headline)
                                .accessibilityAddTraits(.isHeader)

                            VStack(alignment: .leading, spacing: AppSpacing.small) {
                                HStack {
                                    Text("Bu tarif, mevcut malzemelerinize göre hazırlama kolaylığı açısından")
                                        .font(AppFont.body)
                                        .foregroundColor(AppColor.secondaryLabel)
                                    Spacer()
                                    Text("\(Int(recipe.feasibilityScore))/10")
                                        .font(AppFont.title2)
                                        .fontWeight(.bold)
                                        .foregroundColor(feasibilityScoreColor(recipe.feasibilityScore))
                                }

                                ProgressView(value: recipe.feasibilityScore, total: 10)
                                    .progressViewStyle(LinearProgressViewStyle(tint: feasibilityScoreColor(recipe.feasibilityScore)))
                                    .frame(height: 8)
                                    .accessibilityValue("\(Int(recipe.feasibilityScore)) üzerinden 10")
                            }
                            .padding()
                            .background(AppColor.secondaryBackground)
                            .cornerRadius(AppRadius.medium)
                        }
                        .padding(.horizontal)
                    }

                    // Ingredients
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("Malzemeler")
                            .font(AppFont.headline)
                            .padding(.horizontal)
                            .accessibilityAddTraits(.isHeader)

                        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                            ForEach(recipe.ingredients) { ingredient in
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(AppColor.secondary)
                                        .accessibilityHidden(true) // Decorative
                                    Text(ingredient.name)
                                        .font(AppFont.body)

                                    Spacer()

                                    if let quantity = ingredient.quantity, let unit = ingredient.unit {
                                        Text("\(quantity, specifier: "%.0f") \(unit)")
                                            .font(AppFont.subheadline)
                                            .foregroundColor(AppColor.secondaryLabel)
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }

                    // Instructions
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("Yapılışı")
                            .font(AppFont.headline)
                            .padding(.horizontal)
                            .accessibilityAddTraits(.isHeader)

                        VStack(alignment: .leading, spacing: AppSpacing.small) {
                            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                                    HStack(alignment: .top, spacing: AppSpacing.small) {
                                        ZStack {
                                            Circle()
                                                .fill(AppColor.primary)
                                                .frame(width: 24, height: 24)

                                            Text("\(index + 1)")
                                                .font(AppFont.body)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                        }

                                        Text(step)
                                            .font(AppFont.body)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(.horizontal)
                                }
                            }
                        }
                    }

                    // Action buttons
                    VStack(spacing: AppSpacing.medium) {
                        Button(action: {
                // Add to Meal Plan
                showingAddToMealPlan = true
            }) {
                            HStack {
                                Image(systemName: "calendar.badge.plus")
                                Text("Yemek Planına Ekle")
                                    .font(AppFont.headline)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(AppColor.primary)
                            .foregroundColor(.white)
                            .cornerRadius(AppRadius.medium)
                            .accessibilityLabel("Yemek planına ekle")
                            .accessibilityIdentifier("button_add_to_meal_plan")
                        }

                        Button(action: {
                            showingShareSheet = true
                        }) {
                            HStack {
                                Image(systemName: "square.and.arrow.up")
                                Text("Paylaş")
                                    .font(AppFont.headline)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(AppColor.secondary)
                            .foregroundColor(.white)
                            .cornerRadius(AppRadius.medium)
                            .accessibilityLabel("Tarifi paylaş")
                            .accessibilityIdentifier("button_share_recipe")
                        }

                        Button(action: {
                            showingNotes = true
                        }) {
                            HStack {
                                Image(systemName: "text.badge.plus")
                                Text("Not Ekle")
                                    .font(AppFont.headline)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(AppColor.tertiary)
                            .foregroundColor(.white)
                            .cornerRadius(AppRadius.medium)
                            .accessibilityLabel("Not ekle")
                            .accessibilityIdentifier("button_add_notes")
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .padding()
        }
        .edgesIgnoringSafeArea(.top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    isFavorite.toggle()
                    saveFavoriteState()
                }) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(AppFont.title3)
                        .foregroundColor(isFavorite ? AppColor.quaternary : AppColor.label)
                        .accessibilityLabel(isFavorite ? "Favorilerden kaldır" : "Favorilere ekle")
                        .accessibilityIdentifier("button_favorite_recipe")
                }
            }
        }
        .sheet(isPresented: $showingShareSheet) {
            ShareLink(
                item: "\(recipe.title)\n\n\(recipe.summary)\n\nMalzemeler:\n\(recipe.ingredients.map { "- \($0.name) \($0.quantity.map { "\($0, specifier: "%.0f")" } ?? "") \($0.unit ?? "")" }.joined(separator: "\n"))\n\nYapılışı:\n\(recipe.steps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))",
                subject: Text(recipe.title),
                message: Text("NeYesem'ten tarif paylaşımı")
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showingNotes) {
            VStack(spacing: AppSpacing.medium) {
                TextField("Notlarınızı buraya yazın...", text: $notes, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .padding()

                Button("Kaydet") {
                    // Save notes to UserDefaults
                    var savedNotes = UserDefaults.standard.dictionary(forKey: "recipe_notes") as? [String: String] ?? [:]
                    savedNotes[recipe.id.uuidString] = notes
                    UserDefaults.standard.set(savedNotes, forKey: "recipe_notes")
                    showingNotes = false
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.primary)
                .padding()
            }
            .padding()
            .presentationDetents([.medium])
            .onAppear {
                // Load existing notes
                let savedNotes = UserDefaults.standard.dictionary(forKey: "recipe_notes") as? [String: String] ?? [:]
                notes = savedNotes[recipe.id.uuidString] ?? ""
            }
        }
        .sheet(isPresented: $showingAddToMealPlan) {
            AddToMealPlanView(recipe: recipe, viewModel: mealPlanViewModel)
        }
        .accessibilityIdentifier("screen_recipe_detail")
        .onAppear {
            loadFavoriteState()
        }
    }

    private func loadFavoriteState() {
        let favorites = UserDefaults.standard.stringArray(forKey: favoritesKey) ?? []
        isFavorite = favorites.contains(recipe.id.uuidString)
    }

    private func saveFavoriteState() {
        var favorites = UserDefaults.standard.stringArray(forKey: favoritesKey) ?? []
        if isFavorite {
            if !favorites.contains(recipe.id.uuidString) {
                favorites.append(recipe.id.uuidString)
            }
        } else {
            favorites.removeAll { $0 == recipe.id.uuidString }
        }
        UserDefaults.standard.set(favorites, forKey: favoritesKey)
    }

    private func getDifficultyColor(_ difficulty: Difficulty) -> Color {
        switch difficulty {
        case .easy: return AppColor.secondary
        case .medium: return AppColor.tertiary
        case .hard: return AppColor.quaternary
        }
    }

    private func getTagColor(_ tag: DietTag) -> Color {
        switch tag {
        case .vegan, .vegetarian: return AppColor.secondary
        case .glutenFree, .dairyFree, .lactoseFree: return AppColor.primary
        case .nutFree: return AppColor.tertiary
        case .lowCarb, .lowFat: return AppColor.quaternary
        case .highProtein: return AppColor.quaternary // placeholder
        case .kosher, .halal: return AppColor.quaternary // placeholder
        }
    }

    private func feasibilityScoreColor(_ score: Double) -> Color {
        if score >= 8 {
            return AppColor.secondary
        } else if score >= 5 {
            return AppColor.tertiary
        } else {
            return AppColor.quaternary
        }
    }
}

// MARK: - Add to Meal Plan View

struct AddToMealPlanView: View {
    @Environment(\.dismiss) var dismiss
    let recipe: Recipe
    @ObservedObject var viewModel: MealPlanViewModel
    @State private var selectedDate = Date()
    @State private var selectedMealType: MealType = .dinner
    @State private var servings: Int
    @State private var notes: String = ""

    init(recipe: Recipe, viewModel: MealPlanViewModel) {
        self.recipe = recipe
        self.viewModel = viewModel
        _servings = State(initialValue: recipe.servings)
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Tarih ve Öğün")) {
                    DatePicker("Tarih", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "tr_TR"))

                    Picker("Öğün", selection: $selectedMealType) {
                        ForEach(MealType.allCases) { type in
                            Label(type.displayName, systemImage: type.iconName).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(header: Text("Tarif")) {
                    HStack {
                        Text(recipe.title)
                            .font(AppFont.body)
                            .foregroundColor(AppColor.label)
                        Spacer()
                    }

                    HStack(spacing: AppSpacing.medium) {
                        Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                        Label("\(recipe.servings) porsiyon", systemImage: "person.2")
                    }
                    .font(AppFont.caption1)
                    .foregroundColor(AppColor.secondaryLabel)
                }

                Section(header: Text("Porsiyon")) {
                    Stepper("\(servings) porsiyon", value: $servings, in: 1...20)
                }

                Section(header: Text("Notlar")) {
                    TextField("Not ekleyin (isteğe bağlı)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Yemek Planına Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kaydet") {
                        viewModel.selectedDate = selectedDate
                        viewModel.selectedMealType = selectedMealType
                        viewModel.selectedRecipe = recipe
                        viewModel.selectedServings = servings
                        viewModel.notes = notes
                        viewModel.addMealPlan()
                        dismiss()
                    }
                }
            }
        }
        .accessibilityIdentifier("sheet_add_to_meal_plan")
    }
}