// Importers/Callers: Features/AIChef/AIChefView.swift, MainTabView.swift
// Affected API: FirebaseFunctions, FirebaseFirestore, Auth
// Data Schemas: Recipe, RecipeIngredient, Difficulty, Category, NutritionInfo, DietTag, UserPreferences, DietaryPreference
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

import Foundation
import Combine
import FirebaseFunctions
import FirebaseFirestore
import FirebaseAuth

@MainActor
final class AIChefViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var generatedRecipe: Recipe?
    @Published var isGenerating = false
    @Published var errorMessage: String?
    @Published var customQuery = ""
    @Published var barcodeResult: String?
    @Published var preferences = UserPreferences()

    // MARK: - Private Properties
    private let functions = Functions.functions()
    private let db = Firestore.firestore()
    private var authManager: AuthManager?
    private var inventoryViewModel: InventoryViewModel?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init() {}

    // MARK: - Dependencies
    func setDependencies(authManager: AuthManager, inventoryViewModel: InventoryViewModel) {
        self.authManager = authManager
        self.inventoryViewModel = inventoryViewModel
    }

    // MARK: - Generate Recipe

    /// Generates a recipe using the AI Chef (Vertex AI Gemini Pro)
    func generateRecipe(query: String) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Lütfen bir sorgu girin"
            return
        }

        isGenerating = true
        errorMessage = nil

        // Build context from inventory and preferences
        let context = buildContext()
        let fullPrompt = buildPrompt(query: query, context: context)

        Task {
            do {
                let recipe = try await callAIChefFunction(prompt: fullPrompt)
                await MainActor.run {
                    self.generatedRecipe = recipe
                    self.isGenerating = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isGenerating = false
                }
            }
        }
    }

    // MARK: - Save Recipe

    /// Saves the generated recipe to Firestore
    func saveRecipe(_ recipe: Recipe) {
        guard let user = authManager?.currentUser, !user.uid.isEmpty else {
            errorMessage = "Kullanıcı oturumu açmamış"
            return
        }

        var data = recipe.toDictionary()
        data["ownerId"] = user.uid
        data["ownerType"] = OwnerType.user.rawValue
        data["createdBy"] = user.email ?? "unknown"
        data["source"] = ItemSource.aiGenerated.rawValue

        db.collection("recipes").addDocument(data: data) { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.errorMessage = "Tarif kaydedilemedi: \(error.localizedDescription)"
                } else {
                    self?.errorMessage = nil
                }
            }
        }
    }

    // MARK: - Private Methods

    private func buildContext() -> String {
        var contextParts: [String] = []

        // Add inventory items
        if let inventory = inventoryViewModel {
            let items = inventory.items.prefix(20).map { "\($0.displayName) (\($0.quantity ?? 0) \($0.unit ?? ""))" }
            if !items.isEmpty {
                contextParts.append("Envanter: \(items.joined(separator: ", "))")
            }
        }

        // Add preferences
        if !preferences.dietaryPreferences.isEmpty {
            contextParts.append("Diyet tercihleri: \(preferences.dietaryPreferences.map { $0.rawValue }.joined(separator: ", "))")
        }

        if !preferences.dislikedIngredients.isEmpty {
            contextParts.append("Sevmediği malzemeler: \(preferences.dislikedIngredients.joined(separator: ", "))")
        }

        if !preferences.allergies.isEmpty {
            contextParts.append("Alerjiler: \(preferences.allergies.joined(separator: ", "))")
        }

        return contextParts.joined(separator: "\n")
    }

    private func buildPrompt(query: String, context: String) -> String {
        var prompt = """
        Sen profesyonel bir aşçısın. Kullanıcının malzemelerine ve tercihlerine göre pratik, lezzetli ve dengeli tarifler öneriyorsun.

        Kullanıcı isteği: \(query)
        """

        if !context.isEmpty {
            prompt += "\n\nKullanıcı bağlamı:\n\(context)"
        }

        prompt += """

        Lütfen şu formatta JSON yanıtı ver:
        {
            "title": "Tarif adı",
            "summary": "Kısa açıklama",
            "cookTimeMinutes": 30,
            "servings": 4,
            "difficulty": "easy|medium|hard",
            "category": "main|soup|salad|dessert|breakfast|snack|side|drink",
            "dietTags": ["vegetarian", "gluten-free", ...],
            "ingredients": [
                {"name": "Malzeme adı", "quantity": 200, "unit": "g", "normalizedName": "malzeme_adı"},
                ...
            ],
            "steps": ["Adım 1", "Adım 2", ...],
            "allergens": ["gluten", "dairy", ...],
            "nutrition": {
                "energyKcal": 350,
                "proteins": 20,
                "carbohydrates": 40,
                "fat": 15,
                "fiber": 5,
                "sugar": 8,
                "salt": 1.2
            },
            "expiryAlert": false
        }

        Kural:
        - Sadece geçerli JSON döndür
        - Miktarlar gerçekçi olmalı
        - Adımlar net ve sıralı olmalı
        - Türkçe yanıt ver
        """

        return prompt
    }

    private func callAIChefFunction(prompt: String) async throws -> Recipe {
        let callable = functions.httpsCallable("generateRecipe")
        let result = try await callable.call(["prompt": prompt])

        guard let data = result.data as? [String: Any] else {
            throw NSError(domain: "AIChefViewModel", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid function response"])
        }

        return try parseRecipe(from: data)
    }

    private func parseRecipe(from data: [String: Any]) throws -> Recipe {
        guard let title = data["title"] as? String,
              let summary = data["summary"] as? String,
              let cookTimeMinutes = data["cookTimeMinutes"] as? Int,
              let servings = data["servings"] as? Int,
              let difficultyRaw = data["difficulty"] as? String,
              let categoryRaw = data["category"] as? String,
              let ingredientsData = data["ingredients"] as? [[String: Any]],
              let steps = data["steps"] as? [String] else {
            throw NSError(domain: "AIChefViewModel", code: -2, userInfo: [NSLocalizedDescriptionKey: "Missing required fields in recipe response"])
        }

        let difficulty = Difficulty(rawValue: difficultyRaw.lowercased()) ?? .medium
        let category = Category(rawValue: categoryRaw.lowercased()) ?? .main

        let ingredients = ingredientsData.compactMap { dict -> RecipeIngredient? in
            guard let name = dict["name"] as? String else { return nil }
            let quantity = dict["quantity"] as? Double
            let unit = dict["unit"] as? String
            let normalizedName = (dict["normalizedName"] as? String) ?? name.lowercased().replacingOccurrences(of: " ", with: "_")
            return RecipeIngredient(
                name: name,
                quantity: quantity,
                unit: unit,
                normalizedName: normalizedName
            )
        }

        let dietTagsData = data["dietTags"] as? [String] ?? []
        let dietTags = dietTagsData.compactMap { DietTag(rawValue: $0.lowercased()) }

        let allergens = data["allergens"] as? [String] ?? []

        let nutritionInfo: NutritionInfo? = {
            guard let nutritionData = data["nutrition"] as? [String: Any] else { return nil }
            return NutritionInfo(
                energyKcal: nutritionData["energyKcal"] as? Double,
                proteins: nutritionData["proteins"] as? Double,
                carbohydrates: nutritionData["carbohydrates"] as? Double,
                fat: nutritionData["fat"] as? Double,
                fiber: nutritionData["fiber"] as? Double,
                sugar: nutritionData["sugar"] as? Double,
                salt: nutritionData["salt"] as? Double
            )
        }()

        let expiryAlert = data["expiryAlert"] as? Bool ?? false
        let feasibilityScore = data["feasibilityScore"] as? Double ?? 5.0
        let imageName = data["imageName"] as? String

        return Recipe(
            id: UUID(),
            title: title,
            summary: summary,
            ingredients: ingredients,
            steps: steps,
            cookTimeMinutes: cookTimeMinutes,
            servings: servings,
            difficulty: difficulty,
            category: category,
            imageName: imageName,
            nutrition: nutritionInfo,
            dietTags: dietTags,
            feasibilityScore: feasibilityScore,
            expiryAlert: expiryAlert,
            allergens: allergens
        )
    }
}

// MARK: - Supporting Models

struct UserPreferences: Codable {
    var dietaryPreferences: [DietaryPreference] = []
    var dislikedIngredients: [String] = []
    var allergies: [String] = []
    var maxCookTime: Int = 60
    var preferredCuisines: [String] = []
    var householdSize: Int = 2
}

enum DietaryPreference: String, CaseIterable, Codable {
    case vegetarian = "vegetarian"
    case vegan = "vegan"
    case glutenFree = "gluten-free"
    case dairyFree = "dairy-free"
    case keto = "keto"
    case lowCarb = "low-carb"
    case highProtein = "high-protein"
    case halal = "halal"

    var displayName: String {
        switch self {
        case .vegetarian: return "Vejetaryen"
        case .vegan: return "Vegan"
        case .glutenFree: return "Glutensiz"
        case .dairyFree: return "Laktozsuz"
        case .keto: return "Ketojenik"
        case .lowCarb: return "Düşük Karbonhidrat"
        case .highProtein: return "Yüksek Protein"
        case .halal: return "Helal"
        }
    }
}

struct PreferencesView: View {
    @EnvironmentObject var aiChefViewModel: AIChefViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Diyet Tercihleri")) {
                    ForEach(DietaryPreference.allCases, id: \.self) { preference in
                        Toggle(preference.displayName, isOn: Binding(
                            get: { aiChefViewModel.preferences.dietaryPreferences.contains(preference) },
                            set: { isOn in
                                if isOn {
                                    aiChefViewModel.preferences.dietaryPreferences.append(preference)
                                } else {
                                    aiChefViewModel.preferences.dietaryPreferences.removeAll { $0 == preference }
                                }
                            }
                        ))
                    }
                }

                Section(header: Text("Alerjiler")) {
                    ForEach(["Gluten", "Süt", "Yumurta", "Fıstık", "Soya", "Balık", "Kabuklu deniz ürünleri"], id: \.self) { allergen in
                        Toggle(allergen, isOn: Binding(
                            get: { aiChefViewModel.preferences.allergies.contains(allergen) },
                            set: { isOn in
                                if isOn {
                                    aiChefViewModel.preferences.allergies.append(allergen)
                                } else {
                                    aiChefViewModel.preferences.allergies.removeAll { $0 == allergen }
                                }
                            }
                        ))
                    }
                }

                Section(header: Text("Sevmediğiniz Malzemeler")) {
                    ForEach(aiChefViewModel.preferences.dislikedIngredients, id: \.self) { ingredient in
                        Text(ingredient)
                    }
                    .onDelete { indexSet in
                        aiChefViewModel.preferences.dislikedIngredients.remove(atOffsets: indexSet)
                    }

                    HStack {
                        TextField("Malzeme ekle", text: $newDislikedIngredient)
                        Button("Ekle") {
                            if !newDislikedIngredient.trimmingCharacters(in: .whitespaces).isEmpty {
                                aiChefViewModel.preferences.dislikedIngredients.append(newDislikedIngredient.trimmingCharacters(in: .whitespaces))
                                newDislikedIngredient = ""
                            }
                        }
                    }
                }

                Section(header: Text("Diğer Ayarlar")) {
                    Stepper("Maksimum pişirme süresi: \(aiChefViewModel.preferences.maxCookTime) dk", value: $aiChefViewModel.preferences.maxCookTime, in: 5...180, step: 5)
                    Stepper("Hane büyüklüğü: \(aiChefViewModel.preferences.householdSize) kişi", value: $aiChefViewModel.preferences.householdSize, in: 1...10)
                }
            }
            .navigationTitle("AI Şef Tercihleri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    @State private var newDislikedIngredient = ""
}