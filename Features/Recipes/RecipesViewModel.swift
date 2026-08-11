import Foundation
import Combine
import FirebaseFirestore

// Importers/Callers: Features/Recipes/RecipesView.swift, MainTabView.swift (environmentObject)
// Affected API: Recipe filtering, inventory integration, Difficulty, DietTag
// Data Schemas: Recipe, DietTag, Difficulty, InventoryItem
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

// MARK: - Models (Using shared models from Features/Shared/Models/RecipeModels.swift)

@MainActor
final class RecipesViewModel: ObservableObject {
    @Published var allRecipes: [Recipe] = []
    @Published var filteredRecipes: [Recipe] = []

    // Filter criteria
    @Published var selectedDietTags: Set<DietTag> = []
    @Published var minFeasibilityScore: Double = 0.0
    @Published var maxCookTime: Int = 180 // max 3 hours
    @Published var minCookTime: Int = 0
    @Published var maxServings: Int = 20
    @Published var minServings: Int = 1
    @Published var selectedDifficulties: Set<Difficulty> = []
    @Published var ingredientSearch: String = ""

    private var inventoryViewModel: InventoryViewModel
    private var cancellables = Set<AnyCancellable>()

    init(inventoryViewModel: InventoryViewModel) {
        self.inventoryViewModel = inventoryViewModel
        loadRecipes()
        setupSubscriptions()
    }

    private func loadRecipes() {
        // Load recipes from local JSON file
        if let url = Bundle.main.url(forResource: "Recipes", withExtension: "json") {
            do {
                let data = try Data(contentsOf: url)
                let recipes = try JSONDecoder().decode([Recipe].self, from: data)
                self.allRecipes = recipes
            } catch {
                print("Error loading recipes from JSON: \(error)")
                self.allRecipes = []
            }
        } else {
            print("Recipes.json not found in bundle")
            self.allRecipes = []
        }
        applyFilters()
    }

    private func setupSubscriptions() {
        // Update filters when any changes
        $selectedDietTags
            .combineLatest($minFeasibilityScore, $minCookTime, $maxCookTime, $minServings, $maxServings, $selectedDifficulties, $ingredientSearch)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyFilters()
            }
            .store(in: &cancellables)

        // Also update when inventory changes (if we want to filter by available ingredients)
        // For now, we'll rely on manual refresh or we can add a button.
        // We'll skip for simplicity.
    }

    func applyFilters() {
        var filtered = allRecipes

        // Filter by diet tags
        if !selectedDietTags.isEmpty {
            filtered = filtered.filter { recipe in
                let recipeTags = Set(recipe.dietTags)
                return selectedDietTags.isSubset(of: recipeTags)
            }
        }

        // Filter by feasibility score
        if minFeasibilityScore > 0 {
            filtered = filtered.filter { $0.feasibilityScore >= minFeasibilityScore }
        }

        // Filter by cook time
        filtered = filtered.filter { $0.cookTimeMinutes >= minCookTime && $0.cookTimeMinutes <= maxCookTime }

        // Filter by servings
        filtered = filtered.filter { $0.servings >= minServings && $0.servings <= maxServings }

        // Filter by difficulty
        if !selectedDifficulties.isEmpty {
            filtered = filtered.filter { selectedDifficulties.contains($0.difficulty) }
        }

        // Filter by ingredient search (case-insensitive)
        if !ingredientSearch.isEmpty {
            let lowercasedSearch = ingredientSearch.lowercased()
            filtered = filtered.filter { recipe in
                recipe.ingredients.contains { ingredient in
                    ingredient.name.lowercased().contains(lowercasedSearch) ||
                    ingredient.normalizedName.lowercased().contains(lowercasedSearch)
                }
            }
        }

        // TODO: Filter by available ingredients (if we want to show only recipes we can make with current inventory)
        // This would require checking if the recipe's ingredients are a subset of the user's inventory.
        // We'll leave it as a future enhancement or add a toggle.

        self.filteredRecipes = filtered
    }

    // MARK: - Public Methods
    func refresh() {
        loadRecipes()
    }
}