import Foundation

// MARK: - Shared Recipe Models used across Recipes and AIChef features
struct Recipe: Identifiable, Equatable, Codable {
    let id: UUID
    let title: String
    let summary: String
    let ingredients: [RecipeIngredient]
    let steps: [String]
    let cookTimeMinutes: Int
    let servings: Int
    let difficulty: Difficulty
    let category: Category
    let imageName: String?
    let nutrition: NutritionInfo?
    let dietTags: [DietTag]
    let feasibilityScore: Double // 0-10, higher is more feasible
    let expiryAlert: Bool
    let allergens: [String]

    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "id": id.uuidString,
            "title": title,
            "summary": summary,
            "ingredients": ingredients.map { $0.toDictionary() },
            "steps": steps,
            "cookTimeMinutes": cookTimeMinutes,
            "servings": servings,
            "difficulty": difficulty.rawValue,
            "category": category.rawValue,
            "dietTags": dietTags.map { $0.rawValue },
            "feasibilityScore": feasibilityScore,
            "expiryAlert": expiryAlert,
            "allergens": allergens
        ]
        if let imageName = imageName {
            dict["imageName"] = imageName
        }
        if let nutrition = nutrition {
            dict["nutrition"] = nutrition.toDictionary()
        }
        return dict
    }
}

struct RecipeIngredient: Identifiable, Equatable, Codable {
    let id = UUID()
    let name: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?

    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "name": name,
            "normalizedName": normalizedName
        ]
        if let quantity = quantity { dict["quantity"] = quantity }
        if let unit = unit { dict["unit"] = unit }
        return dict
    }
}

enum Difficulty: String, CaseIterable, Codable {
    case easy = "Kolay"
    case medium = "Orta"
    case hard = "Zor"
}

enum Category: String, CaseIterable, Codable {
    case kahvalti = "Kahvaltı"
    case corba = "Çorba"
    case zeytinyagli = "Zeytinyağlı"
    case anaYemek = "Ana Yemek"
    case yanYemek = "Yan Yemek"
    case salata = "Salata"
    case atisirmalik = "Atıştırmalık"
    case tatli = "Tatlı"
    case icecek = "İçecek"
}

struct NutritionInfo: Equatable, Codable {
    let calories: Int // kcal per serving
    let protein: Double // grams per serving
    let carbs: Double // grams per serving
    let fat: Double // grams per serving
    let fiber: Double // grams per serving
    let sugar: Double // grams per serving

    func toDictionary() -> [String: Any] {
        [
            "calories": calories,
            "protein": protein,
            "carbs": carbs,
            "fat": fat,
            "fiber": fiber,
            "sugar": sugar
        ]
    }
}

enum DietTag: String, CaseIterable, Codable {
    case vegetarian = "Vejetaryen"
    case vegan = "Vegan"
    case glutenFree = "Glütensiz"
    case lactoseFree = "Laktozsuz"
    case nutFree = "Ürünsüz"
    case dairyFree = "Sütsüz"
    case lowCarb = "Düşük Karbonhidrat"
    case lowFat = "Düşük Yağ"
    case highProtein = "Yüksek Protein"
    case kosher = "Kosher"
    case halal = "Halal"
}

extension Difficulty {
    static func fromAIValue(_ value: String) -> Difficulty {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "easy", "kolay": return .easy
        case "hard", "zor": return .hard
        default: return .medium
        }
    }
}

extension Category {
    static func fromAIValue(_ value: String) -> Category {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "kahvalti", "kahvaltı", "breakfast": return .kahvalti
        case "corba", "çorba", "soup": return .corba
        case "zeytinyagli", "zeytinyağlı": return .zeytinyagli
        case "anayemek", "ana yemek", "main", "anayemek": return .anaYemek
        case "yan yemek", "yanyemek", "side", "yanyemek": return .yanYemek
        case "salata", "salad": return .salata
        case "atisirmalik", "atıştırmalık", "snack": return .atisirmalik
        case "tatli", "tatlı", "dessert": return .tatli
        case "icecek", "içecek", "drink": return .icecek
        default: return .anaYemek
        }
    }
}

extension DietTag {
    static func fromAIValue(_ value: String) -> DietTag? {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "vegetarian", "vejetaryen": return .vegetarian
        case "vegan": return .vegan
        case "glutenfree", "gluten-free", "glütensiz", "glutensiz": return .glutenFree
        case "lactosefree", "lactose-free", "laktozsuz": return .lactoseFree
        case "nutfree", "nut-free": return .nutFree
        case "dairyfree", "dairy-free", "sütsüz", "laktozsuz": return .dairyFree
        case "lowcarb", "low-carb": return .lowCarb
        case "lowfat", "low-fat": return .lowFat
        case "highprotein", "high-protein": return .highProtein
        case "kosher": return .kosher
        case "halal", "helal": return .halal
        default: return nil
        }
    }
}
