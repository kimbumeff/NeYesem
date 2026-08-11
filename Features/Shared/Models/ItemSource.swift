import Foundation

// Importers/Callers: Features/Shopping/ShoppingView.swift, Features/Inventory/InventoryView.swift, Features/MealPlanning/MealPlanViewModel.swift
// Affected API: ItemSource enum for tracking item origin
// Data Schemas: ItemSource
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

/// Shared ItemSource enum used across Inventory and Shopping features
enum ItemSource: String, CaseIterable, Codable {
    case manual = "Elle Eklendi"
    case photoScan = "Fotoğraf Tarama"
    case shoppingList = "Alışveriş Listesi"
    case mealPlan = "Yemek Planından"
    case recipe = "Tariften"
    case aiRecipe = "AI Üretti"
    case aiGenerated = "AI Üretti"
    case inventory = "Stoktan"

    var intValue: Int {
        switch self {
        case .manual: return 0
        case .photoScan: return 1
        case .shoppingList: return 2
        case .mealPlan: return 3
        case .recipe: return 4
        case .aiRecipe: return 5
        case .aiGenerated: return 5 // Same as aiRecipe for backwards compatibility
        case .inventory: return 6
        }
    }

    static func fromInt(_ value: Int) -> ItemSource {
        switch value {
        case 0: return .manual
        case 1: return .photoScan
        case 2: return .shoppingList
        case 3: return .mealPlan
        case 4: return .recipe
        case 5: return .aiRecipe
        case 6: return .inventory
        default: return .manual
        }
    }

    // Localized display name
    var localizedName: String {
        switch self {
        case .manual: return String(localized: "itemsource.manual")
        case .photoScan: return String(localized: "itemsource.photoScan")
        case .shoppingList: return String(localized: "itemsource.shoppingList")
        case .mealPlan: return String(localized: "itemsource.mealPlan")
        case .recipe: return String(localized: "itemsource.recipe")
        case .aiRecipe, .aiGenerated: return String(localized: "itemsource.aiRecipe")
        case .inventory: return String(localized: "itemsource.inventory")
        }
    }
}