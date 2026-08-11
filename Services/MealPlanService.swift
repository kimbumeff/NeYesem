// Importers/Callers: Features/MealPlanning/MealPlanViewModel.swift (will call MealPlanService)
// Affected API: Firebase Firestore
// Data Schemas: MealPlan, MealType
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import Foundation
import FirebaseFirestore

// MARK: - Meal Type Enum

enum MealType: Int, CaseIterable, Codable, Comparable {
    case breakfast = 0
    case lunch = 1
    case dinner = 2
    case snack = 3

    var displayName: String {
        switch self {
        case .breakfast: return "Kahvaltı"
        case .lunch: return "Öğle Yemeği"
        case .dinner: return "Akşam Yemeği"
        case .snack: return "Ara Öğün"
        }
    }

    var iconName: String {
        switch self {
        case .breakfast: return "cup.and.saucer.fill"
        case .lunch: return "fork.knife"
        case .dinner: return "fork.knife.circle.fill"
        case .snack: return "leaf.fill"
        }
    }

    var color: String {
        switch self {
        case .breakfast: return "orange"
        case .lunch: return "blue"
        case .dinner: return "purple"
        case .snack: return "green"
        }
    }

    static func < (lhs: MealType, rhs: MealType) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

// MARK: - MealPlan Model

struct MealPlan: Identifiable, Equatable, Codable {
    let id: UUID
    let date: Date
    let mealType: MealType
    let recipeId: UUID?
    let recipe: Recipe?
    let notes: String?
    let isCompleted: Bool
    let servings: Int
    let createdBy: String
    let createdAt: Date
    let updatedAt: Date
    var documentID: String?

    init(
        id: UUID = UUID(),
        date: Date,
        mealType: MealType,
        recipeId: UUID? = nil,
        recipe: Recipe? = nil,
        notes: String? = nil,
        isCompleted: Bool = false,
        servings: Int = 1,
        createdBy: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        documentID: String? = nil
    ) {
        self.id = id
        self.date = date
        self.mealType = mealType
        self.recipeId = recipeId
        self.recipe = recipe
        self.notes = notes
        self.isCompleted = isCompleted
        self.servings = servings
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.documentID = documentID
    }

    var dayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        formatter.locale = Locale(identifier: "tr_TR")
        return formatter.string(from: date).capitalized
    }

    var dateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMMM"
        formatter.locale = Locale(identifier: "tr_TR")
        return formatter.string(from: date)
    }

    var shortDateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd/MM"
        return formatter.string(from: date)
    }

    var timeRange: String {
        switch mealType {
        case .breakfast: return "07:00 - 10:00"
        case .lunch: return "12:00 - 15:00"
        case .dinner: return "18:00 - 21:00"
        case .snack: return "10:00 - 17:00"
        }
    }
}

// MARK: - MealPlan Service Protocol

protocol MealPlanServiceProtocol {
    func addMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void)
    func updateMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void)
    func deleteMealPlan(id: String, completion: @escaping (Result<Void, Error>) -> Void)
    func fetchMealPlans(for date: Date, completion: @escaping (Result<[MealPlan], Error>) -> Void)
    func fetchMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void)
    func listenToMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) -> ListenerRegistration
}

// MARK: - MealPlan Service Implementation

final class MealPlanService: MealPlanServiceProtocol {
    private let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func addMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        let data: [String: Any] = [
            "date": Timestamp(date: mealPlan.date),
            "mealType": mealPlan.mealType.rawValue,
            "recipeId": mealPlan.recipeId?.uuidString ?? "",
            "notes": mealPlan.notes ?? "",
            "isCompleted": mealPlan.isCompleted,
            "servings": mealPlan.servings,
            "createdBy": mealPlan.createdBy,
            "createdAt": Timestamp(date: mealPlan.createdAt),
            "updatedAt": Timestamp(date: mealPlan.updatedAt)
        ]

        db.collection("mealPlans").addDocument(data: data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func updateMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let documentID = mealPlan.documentID else {
            completion(.failure(NSError(domain: "MealPlanService", code: -1, userInfo: [NSLocalizedDescriptionKey: "No document ID for meal plan"])))
            return
        }

        let ref = db.collection("mealPlans").document(documentID)

        let data: [String: Any] = [
            "date": Timestamp(date: mealPlan.date),
            "mealType": mealPlan.mealType.rawValue,
            "recipeId": mealPlan.recipeId?.uuidString ?? "",
            "notes": mealPlan.notes ?? "",
            "isCompleted": mealPlan.isCompleted,
            "servings": mealPlan.servings,
            "updatedAt": Timestamp(date: mealPlan.updatedAt)
        ]

        ref.updateData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func deleteMealPlan(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("mealPlans").document(id).delete { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func fetchMealPlans(for date: Date, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        let startOfDay = Calendar.current.startOfDay(for: date)
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)!

        fetchMealPlans(for: startOfDay...endOfDay, completion: completion)
    }

    func fetchMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        let startTimestamp = Timestamp(date: dateRange.lowerBound)
        let endTimestamp = Timestamp(date: dateRange.upperBound)

        db.collection("mealPlans")
            .whereField("date", isGreaterThanOrEqualTo: startTimestamp)
            .whereField("date", isLessThan: endTimestamp)
            .order(by: "date")
            .order(by: "mealType")
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                guard let documents = snapshot?.documents else {
                    completion(.success([]))
                    return
                }

                var mealPlans: [MealPlan] = []

                for document in documents {
                    let data = document.data()
                    let id = document.documentID

                    let dateTimestamp = data["date"] as? Timestamp
                    let mealTypeRaw = data["mealType"] as? Int ?? 0
                    let recipeIdString = data["recipeId"] as? String ?? ""
                    let notes = data["notes"] as? String
                    let isCompleted = data["isCompleted"] as? Bool ?? false
                    let servings = data["servings"] as? Int ?? 1
                    let createdBy = data["createdBy"] as? String ?? ""
                    let createdAtTimestamp = data["createdAt"] as? Timestamp
                    let updatedAtTimestamp = data["updatedAt"] as? Timestamp

                    let date = dateTimestamp?.dateValue() ?? Date()
                    let mealType = MealType(rawValue: mealTypeRaw) ?? .breakfast
                    let recipeId = UUID(uuidString: recipeIdString)
                    let createdAt = createdAtTimestamp?.dateValue() ?? Date()
                    let updatedAt = updatedAtTimestamp?.dateValue() ?? Date()

                    let mealPlan = MealPlan(
                        id: UUID(uuidString: id) ?? UUID(),
                        date: date,
                        mealType: mealType,
                        recipeId: recipeId,
                        notes: notes,
                        isCompleted: isCompleted,
                        servings: servings,
                        createdBy: createdBy,
                        createdAt: createdAt,
                        updatedAt: updatedAt,
                        documentID: id
                    )

                    mealPlans.append(mealPlan)
                }

                completion(.success(mealPlans))
            }
    }

    func listenToMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) -> ListenerRegistration {
        let startTimestamp = Timestamp(date: dateRange.lowerBound)
        let endTimestamp = Timestamp(date: dateRange.upperBound)

        return db.collection("mealPlans")
            .whereField("date", isGreaterThanOrEqualTo: startTimestamp)
            .whereField("date", isLessThan: endTimestamp)
            .order(by: "date")
            .order(by: "mealType")
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                guard let documents = snapshot?.documents else {
                    completion(.success([]))
                    return
                }

                var mealPlans: [MealPlan] = []

                for document in documents {
                    let data = document.data()
                    let id = document.documentID

                    let dateTimestamp = data["date"] as? Timestamp
                    let mealTypeRaw = data["mealType"] as? Int ?? 0
                    let recipeIdString = data["recipeId"] as? String ?? ""
                    let notes = data["notes"] as? String
                    let isCompleted = data["isCompleted"] as? Bool ?? false
                    let servings = data["servings"] as? Int ?? 1
                    let createdBy = data["createdBy"] as? String ?? ""
                    let createdAtTimestamp = data["createdAt"] as? Timestamp
                    let updatedAtTimestamp = data["updatedAt"] as? Timestamp

                    let date = dateTimestamp?.dateValue() ?? Date()
                    let mealType = MealType(rawValue: mealTypeRaw) ?? .breakfast
                    let recipeId = UUID(uuidString: recipeIdString)
                    let createdAt = createdAtTimestamp?.dateValue() ?? Date()
                    let updatedAt = updatedAtTimestamp?.dateValue() ?? Date()

                    let mealPlan = MealPlan(
                        id: UUID(uuidString: id) ?? UUID(),
                        date: date,
                        mealType: mealType,
                        recipeId: recipeId,
                        notes: notes,
                        isCompleted: isCompleted,
                        servings: servings,
                        createdBy: createdBy,
                        createdAt: createdAt,
                        updatedAt: updatedAt,
                        documentID: id
                    )

                    mealPlans.append(mealPlan)
                }

                completion(.success(mealPlans))
            }
    }
}

// MARK: - Mock Service for Testing

#if DEBUG
final class MockMealPlanService: MealPlanServiceProtocol {
    var mockMealPlans: [MealPlan] = []
    var listenerRegistration: ListenerRegistration?

    func addMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        mockMealPlans.append(mealPlan)
        completion(.success(()))
    }

    func updateMealPlan(_ mealPlan: MealPlan, completion: @escaping (Result<Void, Error>) -> Void) {
        if let index = mockMealPlans.firstIndex(where: { $0.id == mealPlan.id }) {
            mockMealPlans[index] = mealPlan
        }
        completion(.success(()))
    }

    func deleteMealPlan(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        mockMealPlans.removeAll { $0.id.uuidString == id }
        completion(.success(()))
    }

    func fetchMealPlans(for date: Date, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let plans = mockMealPlans.filter { plan in
            plan.date >= startOfDay && plan.date < endOfDay
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))
    }

    func fetchMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) {
        let plans = mockMealPlans.filter { plan in
            plan.date >= dateRange.lowerBound && plan.date <= dateRange.upperBound
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))
    }

    func listenToMealPlans(for dateRange: ClosedRange<Date>, completion: @escaping (Result<[MealPlan], Error>) -> Void) -> ListenerRegistration {
        let plans = mockMealPlans.filter { plan in
            plan.date >= dateRange.lowerBound && plan.date <= dateRange.upperBound
        }.sorted { $0.mealType < $1.mealType }

        completion(.success(plans))

        return MockListenerRegistration()
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}
#endif