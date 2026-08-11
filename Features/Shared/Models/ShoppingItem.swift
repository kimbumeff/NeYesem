import Foundation

// Importers/Callers: Features/Shopping/ShoppingView.swift, Features/MealPlanning/MealPlanViewModel.swift
// Affected API: ShoppingItem model for shopping list
// Data Schemas: ShoppingItem, ItemSource
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallera eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

/// Shared Shopping Item model used by both ShoppingView and MealPlanViewModel
struct ShoppingItem: Identifiable, Equatable {
    let id: UUID
    var name: String
    var quantity: Double?
    var unit: String?
    var note: String?
    var source: ItemSource
    var isPurchased: Bool
    var documentID: String? // Firestore document ID
    var category: String?
    var estimatedPrice: Double?
    var actualPrice: Double?
    var priority: Int
    var sourceRecipeId: UUID?
    var createdBy: String?

    // Default initializer for manual entries
    init(
        id: UUID = UUID(),
        name: String,
        quantity: Double? = nil,
        unit: String? = nil,
        note: String? = nil,
        source: ItemSource = .manual,
        isPurchased: Bool = false,
        documentID: String? = nil,
        category: String? = nil,
        estimatedPrice: Double? = nil,
        actualPrice: Double? = nil,
        priority: Int = 0,
        sourceRecipeId: UUID? = nil,
        createdBy: String? = nil
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.note = note
        self.source = source
        self.isPurchased = isPurchased
        self.documentID = documentID
        self.category = category
        self.estimatedPrice = estimatedPrice
        self.actualPrice = actualPrice
        self.priority = priority
        self.sourceRecipeId = sourceRecipeId
        self.createdBy = createdBy
    }

    static func == (lhs: ShoppingItem, rhs: ShoppingItem) -> Bool {
        lhs.id == rhs.id
    }
}

// Extension for MealPlanViewModel convenience
extension ShoppingItem {
    /// Creates a ShoppingItem from a meal plan generated item
    init(
        name: String,
        quantity: Double?,
        unit: String,
        category: String?,
        isCompleted: Bool,
        notes: String?,
        estimatedPrice: Double?,
        actualPrice: Double?,
        priority: Int,
        sourceRecipeId: UUID?,
        createdBy: String
    ) {
        self.init(
            id: UUID(),
            name: name,
            quantity: quantity,
            unit: unit,
            note: notes,
            source: .mealPlan,
            isPurchased: isCompleted,
            documentID: nil,
            category: category,
            estimatedPrice: estimatedPrice,
            actualPrice: actualPrice,
            priority: priority,
            sourceRecipeId: sourceRecipeId,
            createdBy: createdBy
        )
    }

    /// Updates purchase status
    mutating func markPurchased() {
        isPurchased = true
    }

    mutating func markUnpurchased() {
        isPurchased = false
    }
}