// Importers/Callers: HomeView.swift (QuickActionButton for AI Chef tab), MainTabView.swift (AI Chef tab)
// Affected API: SwiftUI, FirebaseFunctions
// Data Schemas: Recipe, RecipeIngredient, Difficulty, Category, NutritionInfo, DietTag, UserPreferences, DietaryPreference
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

import SwiftUI
import FirebaseFunctions

struct AIChefView: View {
    @EnvironmentObject var inventoryViewModel: InventoryViewModel
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var viewModel = AIChefViewModel()
    @State private var showingPreferences = false
    @State private var showingRecipeDetail = false
    @State private var selectedRecipe: Recipe?
    @State private var showContent = false
    @State private var showingBarcode = false

    var body: some View {
        NavigationView {
            VStack(spacing: AppSpacing.large) {
                // Header
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Text("AI Chef")
                        .font(AppFont.title2)
                        .fontWeight(.bold)
                        .foregroundColor(AppColor.label)

                    Text("Kişiselleştirilmiş tarif önerileri")
                        .font(AppFont.subheadline)
                        .foregroundColor(AppColor.secondaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .opacity(showContent ? 1.0 : 0.0)
                .offset(y: showContent ? 0 : 20)
                .animation(.spring(response: 0.5, dampingFraction: 0.6), value: showContent)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                // Quick action buttons
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: AppSpacing.medium) {
                    QuickActionButton(
                        title: "Hızlı",
                        icon: "clock.fill",
                        color: AppColor.tertiary,
                        action: {
                            viewModel.generateRecipe(query: "Hızlı yemek (30 dakikadan az)")
                        }
                    )
                    .accessibilityIdentifier("button_quick_recipe")

                    QuickActionButton(
                        title: "Düşük Kalori",
                        icon: "flame.fill",
                        color: AppColor.quaternary,
                        action: {
                            viewModel.generateRecipe(query: "Düşük kalori")
                        }
                    )
                    .accessibilityIdentifier("button_low_calorie_recipe")

                    QuickActionButton(
                        title: "Vejetaryen",
                        icon: "leaf.fill",
                        color: AppColor.secondary,
                        action: {
                            viewModel.generateRecipe(query: "Vejetaryen")
                        }
                    )
                    .accessibilityIdentifier("button_vegetarian_recipe")
                }
                .padding(.horizontal)

                // Custom query input
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text("Özel İstek")
                        .font(AppFont.headline)
                        .foregroundColor(AppColor.label)
                        .accessibilityAddTraits(.isHeader)

                    HBox(spacing: AppSpacing.xSmall) {
                        TextField("Örneğin: '20 dakikada farklı bir şey yapmak istiyorum'", text: $viewModel.customQuery)
                            .font(AppFont.body)
                            .padding(.vertical, AppSpacing.xSmall)
                            .padding(.horizontal, AppSpacing.medium)
                            .background(AppColor.secondaryBackground)
                            .cornerRadius(AppRadius.medium)
                            .accessibilityLabel("Özel istek metin alanı")
                            .accessibilityPlaceholder("Örneğin: '20 dakikada farklı bir şey yapmak istiyorum'")
                            .accessibilityIdentifier("textfield_custom_query")

                        Button(action: {
                            viewModel.generateRecipe(query: viewModel.customQuery)
                        }) {
                            Text("Oluştur")
                                .font(AppFont.headline)
                                .foregroundColor(.white)
                                .padding(.vertical, AppSpacing.xSmall)
                                .padding(.horizontal, AppSpacing.medium)
                                .background(AppColor.primary)
                                .cornerRadius(AppRadius.medium)
                        }
                        .disabled(viewModel.isGenerating || viewModel.customQuery.isEmpty)
                        .accessibilityLabel("Özel istekle tarif oluştur")
                        .accessibilityIdentifier("button_generate_recipe")
                    }
                }
                .padding(.horizontal)

                // Generated recipe display
                if let recipe = viewModel.generatedRecipe {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        Text("AI Tarifi")
                            .font(AppFont.headline)
                            .foregroundColor(AppColor.label)
                            .accessibilityAddTraits(.isHeader)

                        VStack(alignment: .leading, spacing: AppSpacing.medium) {
                            HStack {
                                Image(systemName: "wand.and.stars")
                                    .foregroundColor(AppColor.primary)
                                Text("AI tarafından oluşturuldu")
                                    .font(AppFont.caption1)
                                    .foregroundColor(AppColor.primary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("AI tarafından oluşturulan tarif")

                            Text(recipe.title)
                                .font(AppFont.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(AppColor.label)
                                .accessibilityLabel("Başlık: \(recipe.title)")

                            Text(recipe.summary)
                                .font(AppFont.body)
                                .foregroundColor(AppColor.secondaryLabel)
                                .accessibilityLabel("Özet: \(recipe.summary)")

                            HStack(spacing: AppSpacing.medium) {
                                Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                                Spacer()
                                Label("\(recipe.servings) kişi", systemImage: "person.2")
                                Spacer()
                                Label(recipe.difficulty.rawValue, systemImage: "nosign")
                                    .foregroundColor(getDifficultyColor(recipe.difficulty))
                            }
                            .font(AppFont.caption1)
                            .foregroundColor(AppColor.secondaryLabel)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(recipe.cookTimeMinutes) dakika, \(recipe.servings) kişi, \(recipe.difficulty.rawValue) zorluk")

                            // Ingredients
                            VStack(alignment: .leading, spacing: AppSpacing.small) {
                                Text("Malzemeler")
                                    .font(AppFont.headline)
                                    .foregroundColor(AppColor.label)
                                    .accessibilityAddTraits(.isHeader)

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

                            // Allergens
                            if !recipe.allergens.isEmpty {
                                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                                    Text("Alerjenler")
                                        .font(AppFont.headline)
                                        .foregroundColor(AppColor.label)
                                        .accessibilityAddTraits(.isHeader)

                                    FlowLayout {
                                        ForEach(recipe.allergens, id: \.self) { allergen in
                                            Text(allergen)
                                                .font(AppFont.caption1)
                                                .padding(.horizontal, AppSpacing.xSmall)
                                                .padding(.vertical, AppSpacing.xxxSmall)
                                                .background(AppColor.tertiary.opacity(0.2))
                                                .foregroundColor(AppColor.tertiary)
                                                .cornerRadius(AppRadius.xxxSmall)
                                        }
                                    }
                                    .frame(height: 30)
                                }
                                .padding(.horizontal)
                            }

                            // Expiry alert
                            if recipe.expiryAlert {
                                HStack(spacing: AppSpacing.xSmall) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(AppColor.quaternary)
                                    Text("Bu tarif, yakın sürede son kullanma tarihi gelecek malzemeler içeriyor")
                                        .font(AppFont.caption1)
                                        .foregroundColor(AppColor.quaternary)
                                }
                                .padding(.horizontal)
                            }

                            // Instructions
                            VStack(alignment: .leading, spacing: AppSpacing.small) {
                                Text("Yapılışı")
                                    .font(AppFont.headline)
                                    .foregroundColor(AppColor.label)
                                    .accessibilityAddTraits(.isHeader)

                                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                                        HStack(alignment: .top, spacing: AppSpacing.xSmall) {
                                            Text("\(index + 1).")
                                                .font(AppFont.body)
                                                .foregroundColor(AppColor.secondaryLabel)

                                            Text(step)
                                                .font(AppFont.body)
                                        }
                                        .padding(.horizontal)
                                    }
                                }
                            }
                        }
                        .padding()
                        .background(AppColor.background)
                        .cornerRadius(AppRadius.large)
                        .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)

                        // Action buttons
                        HStack(spacing: AppSpacing.medium) {
                            Button(action: {
                                // Add to shopping list or save recipe
                                viewModel.saveRecipe(recipe)
                            }) {
                                HStack {
                                    Image(systemName: "bookmark.fill")
                                    Text("Tarifi Kaydet")
                                }
                                .font(AppFont.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(AppColor.primary)
                                .cornerRadius(AppRadius.medium)
                                .accessibilityLabel("Tarifi kaydet")
                                .accessibilityIdentifier("button_save_recipe")
                            }

                            Button(action: {
                                selectedRecipe = recipe
                                showingRecipeDetail = true
                            }) {
                                HStack {
                                    Image(systemName: "cart.fill")
                                    Text("Alışveriş Listesine Ekle")
                                }
                                .font(AppFont.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(AppColor.secondary)
                                .cornerRadius(AppRadius.medium)
                                .accessibilityLabel("Tarifi alışveriş listesine ekle")
                                .accessibilityIdentifier("button_add_to_shopping")
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                if viewModel.isGenerating {
                    ProgressView("AI tarifi oluşturuluyor...")
                        .progressViewStyle(CircularProgressViewStyle(tint: AppColor.primary))
                        .scaleEffect(1.2)
                        .padding()
                        .accessibilityIdentifier("progress_generating")
                }

                Spacer()
            }
            .padding()
            .background(AppColor.background)
            .navigationTitle("AI Chef")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingPreferences = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(AppFont.body)
                            .foregroundColor(AppColor.primary)
                            .accessibilityLabel("Ayarlar")
                            .accessibilityIdentifier("button_ai_chef_settings")
                    }
                }
            }
            .sheet(isPresented: $showingPreferences) {
                PreferencesView()
            }
            .sheet(isPresented: $showingRecipeDetail) {
                if let recipe = selectedRecipe {
                    RecipeDetailView(recipe: recipe)
                }
            }
            .alert(item: $viewModel.errorMessage) { message in
                Alert(title: Text("Hata"), message: Text(message), dismissButton: .default(Text("Tamam")))
            }
            .onChange(of: viewModel.barcodeResult) { newValue in
                showingBarcode = newValue != nil
            }
            .onAppear {
                // Set the dependencies for the view model from the environment
                viewModel.setDependencies(authManager: authManager, inventoryViewModel: inventoryViewModel)
                // VoiceOver announcement for screen change
                UIAccessibility.post(notification: .screenChanged, argument: nil)
                // Start the animation
                withAnimation(.spring(response: 0.5, dampingFactor: 0.6)) {
                    showContent = true
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(AppColor.primary)
        .accessibilityIdentifier("screen_ai_chef")
    }

    private func getDifficultyColor(_ difficulty: Difficulty) -> Color {
        switch difficulty {
        case .easy: return AppColor.secondary
        case .medium: return AppColor.tertiary
        case .hard: return AppColor.quaternary
        }
    }
}

// ... rest of file unchanged