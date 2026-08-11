// Importers/Callers: Features/Recipes/RecipesView.swift (used in HomeView and MainTabView)
// Affected API: SwiftUI, FirebaseFirestore, Combine
// Data Schemas: Recipe, DietTag, Difficulty
// User's verbatim instruction: selamlar güzelimm 20 görev yapıyorduk en son nerede kaldık

import SwiftUI
import FirebaseFirestore
import Combine

struct RecipesView: View {
    @StateObject private var viewModel: RecipesViewModel
    @State private var selectedTab = 0
    @State private var showingFilters = false

    init(inventoryViewModel: InventoryViewModel) {
        _viewModel = StateObject(wrappedValue: RecipesViewModel(inventoryViewModel: inventoryViewModel))
    }

    var body: some View {
        NavigationView {
            VStack {
                Picker("Seçenekler", selection: $selectedTab) {
                    Text("Dolabımdakilerle").tag(0)
                        .accessibilityLabel("Dolabımdaki malzemelerle yapılabilecek tarifleri göster")
                    Text("1 Malzeme Al").tag(1)
                        .accessibilityLabel("Yalnızca bir malzeme alarak yapılabilecek tarifleri göster")
                    Text("Tüm Tarifler").tag(2)
                        .accessibilityLabel("Tüm tarifleri göster")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Tarif filtreleme seçenekleri")
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("picker_recipe_filter")

                if showingFilters {
                    FilterView(
                        selectedDietTags: $viewModel.selectedDietTags,
                        minFeasibilityScore: $viewModel.minFeasibilityScore,
                        maxCookTime: $viewModel.maxCookTime,
                        minCookTime: $viewModel.minCookTime,
                        maxServings: $viewModel.maxServings,
                        minServings: $viewModel.minServings,
                        selectedDifficulties: $viewModel.selectedDifficulties,
                        ingredientSearch: $viewModel.ingredientSearch
                    )
                    .padding(.horizontal)
                    .accessibilityLabel("Filtreler bölümü")
                    .accessibilityAddTraits(.isHeader)
                    .transition(.move(edge: .top))
                    .accessibilityIdentifier("view_filters")
                }

                switch selectedTab {
                case 0:
                    RecipeListView(
                        recipes: viewModel.filteredRecipes,
                        title: "Dolabımdakilerle"
                    )
                case 1:
                    RecipeListView(
                        recipes: viewModel.filteredRecipes,
                        title: "1 Malzeme Al"
                    )
                case 2:
                    RecipeListView(
                        recipes: viewModel.filteredRecipes,
                        title: "Tüm Tarifler"
                    )
                default:
                    EmptyView()
                }
            }
            .navigationTitle("Tarifler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingFilters.toggle()
                    }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(AppFont.title3)
                    }
                    .accessibilityLabel(showingFilters ? "Filtreleri gizle" : "Filtreleri göster")
                    .accessibilityHint("Filtre panesini açar veya kapatır")
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityIdentifier("button_toggle_filters")
                }
            }
            .accentColor(AppColor.primary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen_recipes")
    }
}

// MARK: - FilterView
struct FilterView: View {
    @Binding var selectedDietTags: Set<DietTag>
    @Binding var minFeasibilityScore: Double
    @Binding var maxCookTime: Int
    @Binding var minCookTime: Int
    @Binding var maxServings: Int
    @Binding var minServings: Int
    @Binding var selectedDifficulties: Set<Difficulty>
    @Binding var ingredientSearch: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            // Diet Tags
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Diyet Etiketleri")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.small) {
                        ForEach(DietTag.allCases, id: \.self) { tag in
                            Button(action: {
                                if selectedDietTags.contains(tag) {
                                    selectedDietTags.remove(tag)
                                } else {
                                    selectedDietTags.insert(tag)
                                }
                            }) {
                                Text(tag.rawValue)
                                    .font(AppFont.subheadline)
                                    .padding(.horizontal, AppSpacing.medium)
                                    .padding(.vertical, AppSpacing.xSmall)
                                    .background(getTagColor(tag).opacity(0.2))
                                    .foregroundColor(getTagColor(tag))
                                    .cornerRadius(AppRadius.small)
                                    .accessibilityLabel("\(tag.rawValue) diyet etiketi")
                            }
                            .accessibilityIdentifier("button_diet_tag_\(tag.rawValue.lowercased().replacingOccurrences(of: " ", with: "_"))")
                        }
                    }
                }
                .frame(height: 36)
            }

            Divider()
                .background(AppColor.separator)

            // Feasibility Score
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Uygunluk Puanı")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    HStack {
                        Text("Minimum puan")
                            .font(AppFont.caption1)
                            .foregroundColor(AppColor.secondaryLabel)
                        Spacer()
                        Text("\(Int(minFeasibilityScore))/10")
                            .font(AppFont.title2)
                            .fontWeight(.bold)
                    }

                    Slider(value: $minFeasibilityScore, in: 0...10, step: 1)
                        .accentColor(AppColor.primary)
                        .accessibilityValue("\(Int(minFeasibilityScore)) üzerinden 10")
                        .accessibilityIdentifier("slider_feasibility_score")
                }
                .padding()
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.medium)
            }
            .padding(.horizontal)

            Divider()

            // Cook Time
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Pişirme Süresi")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Minimum")
                                .font(AppFont.caption1)
                                .foregroundColor(AppColor.secondaryLabel)
                            Text("\(minCookTime) dakika")
                                .font(AppFont.title3)
                                .fontWeight(.bold)
                        }
                        Spacer()
                        VStack(alignment: .leading) {
                            Text("Maksimum")
                                .font(AppFont.caption1)
                                .foregroundColor(AppColor.secondaryLabel)
                            Text("\(maxCookTime) dakika")
                                .font(AppFont.title3)
                                .fontWeight(.bold)
                        }
                    }

                    HStack {
                        VStack {
                            Text("Min")
                            Slider(value: Binding(get: {
                                Double(minCookTime)
                            }, set: {
                                minCookTime = Int($0)
                            }), in: 0...180, step: 5)
                                .accentColor(AppColor.primary)
                                .accessibilityIdentifier("slider_min_cook_time")
                        }

                        Spacer()

                        VStack {
                            Text("Max")
                            Slider(value: Binding(get: {
                                Double(maxCookTime)
                            }, set: {
                                maxCookTime = Int($0)
                            }), in: 0...180, step: 5)
                                .accentColor(AppColor.primary)
                                .accessibilityIdentifier("slider_max_cook_time")
                        }
                    }
                }
                .padding()
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.medium)
            }
            .padding(.horizontal)

            Divider()

            // Servings
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Porsiyon")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Minimum")
                                .font(AppFont.caption1)
                                .foregroundColor(AppColor.secondaryLabel)
                            Text("\(minServings) kişi")
                                .font(AppFont.title3)
                                .fontWeight(.bold)
                        }
                        Spacer()
                        VStack(alignment: .leading) {
                            Text("Maksimum")
                                .font(AppFont.caption1)
                                .foregroundColor(AppColor.secondaryLabel)
                            Text("\(maxServings) kişi")
                                .font(AppFont.title3)
                                .fontWeight(.bold)
                        }
                    }

                    HStack {
                        VStack {
                            Text("Min")
                            Slider(value: Binding(get: {
                                Double(minServings)
                            }, set: {
                                minServings = Int($0)
                            }), in: 1...20, step: 1)
                                .accentColor(AppColor.primary)
                                .accessibilityIdentifier("slider_min_servings")
                        }

                        Spacer()

                        VStack {
                            Text("Max")
                            Slider(value: Binding(get: {
                                Double(maxServings)
                            }, set: {
                                maxServings = Int($0)
                            }), in: 1...20, step: 1)
                                .accentColor(AppColor.primary)
                                .accessibilityIdentifier("slider_max_servings")
                        }
                    }
                }
                .padding()
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.medium)
            }
            .padding(.horizontal)

            Divider()

            // Difficulty
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Zorluk Seviyesi")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    HStack(spacing: AppSpacing.medium) {
                        ForEach(Difficulty.allCases, id: \.self) { difficulty in
                            Button(action: {
                                if selectedDifficulties.contains(difficulty) {
                                    selectedDifficulties.remove(difficulty)
                                } else {
                                    selectedDifficulties.insert(difficulty)
                                }
                            }) {
                                Text(difficulty.rawValue)
                                    .font(AppFont.subheadline)
                                    .padding(.horizontal, AppSpacing.medium)
                                    .padding(.vertical, AppSpacing.xSmall)
                                    .background(selectedDifficulties.contains(difficulty) ? AppColor.primary.opacity(0.2) : AppColor.secondaryBackground)
                                    .foregroundColor(selectedDifficulties.contains(difficulty) ? AppColor.primary : AppColor.label)
                                    .cornerRadius(AppRadius.small)
                                    .accessibilityLabel("\(difficulty.rawValue) zorluk seviyesi")
                            }
                            .accessibilityIdentifier("button_difficulty_\(difficulty.rawValue.lowercased())")
                        }
                    }
                }
                .padding()
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.medium)
            }
            .padding(.horizontal)

            Divider()

            // Ingredient Search
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Malzeme Ara")
                    .font(AppFont.headline)
                    .accessibilityAddTraits(.isHeader)

                TextField("Malzeme adı girin...", text: $ingredientSearch)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal)
                    .accessibilityLabel("Malzeme arama metin alanı")
                    .accessibilityPlaceholder("Malzeme adı girin...")
                    .accessibilityIdentifier("textfield_ingredient_search")
            }
            .padding(.horizontal)
        }
        .padding(.vertical, AppSpacing.large)
        .background(AppColor.background)
        .cornerRadius(AppRadius.large)
        .accessibilityIdentifier("view_filter_panel")
    }
}