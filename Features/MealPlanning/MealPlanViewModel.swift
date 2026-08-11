import Foundation
import Combine
import SwiftUI

// Importers/Callers: Features/MealPlanning/MealPlanView.swift.
// Affected API: MealPlanService, Recipe, InventoryViewModel
// Data Schemas: MealPlan, MealType, ShoppingItem
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

@MainActor
final class MealPlanViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var mealPlans: [MealPlan] = []
    @Published var selectedDate: Date = Date()
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingAddSheet = false
    @Published var showingRecipePicker = false
    @Published var selectedMealType: MealType = .breakfast
    @Published var selectedRecipe: Recipe?
    @Published var selectedServings: Int = 1
    @Published var notes: String = ""

    // MARK: - Dependencies
    private let mealPlanService: MealPlanServiceProtocol
    private let authManager: AuthManager
    private var listenerRegistration: ListenerRegistration?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init(
        mealPlanService: MealPlanServiceProtocol = MealPlanService(),
        authManager: AuthManager
    ) {
        self.mealPlanService = mealPlanService
        self.authManager = authManager
        setupDateListener()
    }

    deinit {
        listenerRegistration?.remove()
    }

    // MARK: - Date Listener Setup
    private func setupDateListener() {
        $selectedDate
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] newDate in
                self?.fetchMealPlansForWeek(containing: newDate)
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Methods

    /// Fetch meal plans for the week containing the given date
    func fetchMealPlansForWeek(containing date: Date) {
        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        let endOfWeek = calendar.date(byAdding: .day, value: 7, to: startOfWeek) ?? date

        isLoading = true
        errorMessage = nil

        mealPlanService.fetchMealPlans(for: startOfWeek...endOfWeek) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let plans):
                    self?.mealPlans = plans
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Fetch meal plans for a specific date
    func fetchMealPlans(for date: Date) {
        mealPlanService.fetchMealPlans(for: date) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let plans):
                    self?.mealPlans = plans
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Start listening to real-time updates for the selected week
    func startListening() {
        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: selectedDate)?.start ?? selectedDate
        let endOfWeek = calendar.date(byAdding: .day, value: 7, to: startOfWeek) ?? selectedDate

        listenerRegistration = mealPlanService.listenToMealPlans(for: startOfWeek...endOfWeek) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let plans):
                    self?.mealPlans = plans
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Stop listening to real-time updates
    func stopListening() {
        listenerRegistration?.remove()
        listenerRegistration = nil
    }

    /// Add a new meal plan
    func addMealPlan() {
        guard let recipe = selectedRecipe,
              let user = authManager.currentUser else {
            errorMessage = "Tarif veya kullanıcı bilgisi eksik"
            return
        }

        let mealPlan = MealPlan(
            date: selectedDate,
            mealType: selectedMealType,
            recipeId: recipe.id,
            recipe: recipe,
            notes: notes.isEmpty ? nil : notes,
            isCompleted: false,
            servings: selectedServings,
            createdBy: user.uid
        )

        isLoading = true
        errorMessage = nil

        mealPlanService.addMealPlan(mealPlan) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success():
                    self?.resetSelection()
                    self?.fetchMealPlansForWeek(containing: self?.selectedDate ?? Date())
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Update an existing meal plan
    func updateMealPlan(_ mealPlan: MealPlan) {
        isLoading = true
        errorMessage = nil

        mealPlanService.updateMealPlan(mealPlan) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success():
                    self?.fetchMealPlansForWeek(containing: self?.selectedDate ?? Date())
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Delete a meal plan
    func deleteMealPlan(_ mealPlan: MealPlan) {
        guard let documentID = mealPlan.documentID else {
            errorMessage = "Silinecek öğe bulunamadı"
            return
        }

        isLoading = true
        errorMessage = nil

        mealPlanService.deleteMealPlan(id: documentID) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success():
                    self?.fetchMealPlansForWeek(containing: self?.selectedDate ?? Date())
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Toggle completion status
    func toggleCompletion(_ mealPlan: MealPlan) {
        var updatedMealPlan = mealPlan
        updatedMealPlan = MealPlan(
            id: mealPlan.id,
            date: mealPlan.date,
            mealType: mealPlan.mealType,
            recipeId: mealPlan.recipeId,
            recipe: mealPlan.recipe,
            notes: mealPlan.notes,
            isCompleted: !mealPlan.isCompleted,
            servings: mealPlan.servings,
            createdBy: mealPlan.createdBy,
            createdAt: mealPlan.createdAt,
            updatedAt: Date(),
            documentID: mealPlan.documentID
        )
        updateMealPlan(updatedMealPlan)
    }

    /// Get meal plans for a specific date
    func mealPlansForDate(_ date: Date) -> [MealPlan] {
        let calendar = Calendar.current
        return mealPlans.filter { calendar.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.mealType < $1.mealType }
    }

    /// Get meal plans for a specific date and meal type
    func mealPlanForDate(_ date: Date, mealType: MealType) -> MealPlan? {
        let calendar = Calendar.current
        return mealPlans.first { plan in
            calendar.isDate(plan.date, inSameDayAs: date) && plan.mealType == mealType
        }
    }

    /// Select a recipe to add to meal plan
    func selectRecipe(_ recipe: Recipe) {
        selectedRecipe = recipe
        selectedServings = recipe.servings
        showingRecipePicker = false
    }

    /// Show the add meal plan sheet
    func showAddSheet(for date: Date, mealType: MealType) {
        selectedDate = date
        selectedMealType = mealType
        selectedRecipe = nil
        notes = ""
        showingAddSheet = true
    }

    /// Reset selection state
    func resetSelection() {
        selectedRecipe = nil
        notes = ""
        showingAddSheet = false
        showingRecipePicker = false
    }

    /// Navigate to previous week
    func previousWeek() {
        if let newDate = Calendar.current.date(byAdding: .day, value: -7, to: selectedDate) {
            selectedDate = newDate
        }
    }

    /// Navigate to next week
    func nextWeek() {
        if let newDate = Calendar.current.date(byAdding: .day, value: 7, to: selectedDate) {
            selectedDate = newDate
        }
    }

    /// Navigate to this week
    func thisWeek() {
        selectedDate = Date()
    }

    /// Generate shopping list from meal plans for the week
    func generateShoppingList(for weekStart: Date) -> [ShoppingItem] {
        let calendar = Calendar.current
        let endOfWeek = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart

        let weekPlans = mealPlans.filter { plan in
            plan.date >= weekStart && plan.date < endOfWeek
        }

        var shoppingItems: [ShoppingItem] = []

        for plan in weekPlans {
            if let recipe = plan.recipe {
                for ingredient in recipe.ingredients {
                    let quantity = (ingredient.quantity ?? 1) * Double(plan.servings) / Double(recipe.servings)
                    let item = ShoppingItem(
                        name: ingredient.name,
                        quantity: quantity,
                        unit: ingredient.unit ?? "adet",
                        category: ingredient.normalizedName,
                        isCompleted: false,
                        notes: "\(plan.mealType.displayName) - \(recipe.title)",
                        estimatedPrice: nil,
                        actualPrice: nil,
                        priority: 1,
                        sourceRecipeId: recipe.id,
                        createdBy: authManager.currentUser?.email ?? "user"
                    )
                    shoppingItems.append(item)
                }
            }
        }

        // Deduplicate by name
        var uniqueItems: [ShoppingItem] = []
        var seenNames: Set<String> = []

        for item in shoppingItems {
            let key = item.name.lowercased()
            if !seenNames.contains(key) {
                seenNames.insert(key)
                uniqueItems.append(item)
            } else if let index = uniqueItems.firstIndex(where: { $0.name.lowercased() == key }) {
                // Merge quantities using convenience initializer
                let existing = uniqueItems[index]
                let merged = ShoppingItem(
                    name: existing.name,
                    quantity: (existing.quantity ?? 0) + (item.quantity ?? 0),
                    unit: existing.unit ?? "adet",
                    category: existing.category,
                    isCompleted: existing.isPurchased,
                    notes: existing.note,
                    estimatedPrice: existing.estimatedPrice,
                    actualPrice: existing.actualPrice,
                    priority: existing.priority,
                    sourceRecipeId: existing.sourceRecipeId,
                    createdBy: existing.createdBy ?? "user"
                )
                uniqueItems[index] = merged
            }
        }

        return uniqueItems
    }
}