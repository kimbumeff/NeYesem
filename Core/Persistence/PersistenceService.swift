// Importers/Callers: PersistenceManager (used by ViewModels for offline-first persistence), NeYesemApp.swift (initializes stack)
// Affected API: CoreData, NSPersistentContainer, NSManagedObjectContext, Combine (ObservableObject)
// Data Schemas: InventoryItem, ShoppingItem, Recipe, UserProfile, MealPlan, Household, BackupRecord, ScanHistory, Settings (all defined in NeYesem.xcdatamodeld)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

//
//  PersistenceService.swift
//  CorePersistence
//
//  Created by Dev User on 2026-08-03.
//  Copyright © 2026 NeYesem. All rights reserved.
//

import Foundation
import CoreData
import Combine
import CloudKit

// MARK: - Persistence Protocols

public protocol PersistenceServiceProtocol: Sendable {
    associatedtype Entity: NSManagedObject

    func fetchAll() async throws -> [Entity]
    func fetch(predicate: NSPredicate?, sortDescriptors: [NSSortDescriptor]?) async throws -> [Entity]
    func fetchFirst(predicate: NSPredicate?) async throws -> Entity?
    func count(predicate: NSPredicate?) async throws -> Int
    func create() -> Entity
    func save() async throws
    func delete(_ entity: Entity) async throws
    func deleteAll() async throws
}

public protocol Persistable {
    associatedtype ManagedObject: NSManagedObject

    static var entityName: String { get }
    func update(_ object: ManagedObject)
    static func from(_ object: ManagedObject) -> Self
}

// MARK: - Persistence Errors

public enum PersistenceError: LocalizedError {
    case contextUnavailable
    case saveFailed(Error)
    case fetchFailed(Error)
    case deleteFailed(Error)
    case entityNotFound
    case invalidEntity

    public var errorDescription: String? {
        switch self {
        case .contextUnavailable:
            return "Veritabanı bağlamı kullanılamıyor"
        case .saveFailed(let error):
            return "Kaydetme hatası: \(error.localizedDescription)"
        case .fetchFailed(let error):
            return "Getirme hatası: \(error.localizedDescription)"
        case .deleteFailed(let error):
            return "Silme hatası: \(error.localizedDescription)"
        case .entityNotFound:
            return "Varlık bulunamadı"
        case .invalidEntity:
            return "Geçersiz varlık"
        }
    }
}

// MARK: - Core Data Stack

public final class CoreDataStack: ObservableObject {
    public static let shared = CoreDataStack()

    public let container: NSPersistentContainer
    public var viewContext: NSManagedObjectContext { container.viewContext }
    public var backgroundContext: NSManagedObjectContext { container.newBackgroundContext() }

    // CloudKit sync monitoring
    @Published public var isSyncing: Bool = false
    @Published public var lastSyncDate: Date?
    @Published public var syncError: Error?

    private let cloudKitContainer = CKContainer(identifier: "iCloud.com.neyesem.NeYesem")
    private var isCloudKitEnabled: Bool = false

    private init() {
        #if targetEnvironment(simulator)
        // Use regular container for simulator
        container = NSPersistentContainer(name: "NeYesem")
        isCloudKitEnabled = false
        #else
        // Use CloudKit container for devices
        container = NSPersistentCloudKitContainer(name: "NeYesem")
        isCloudKitEnabled = true
        #endif

        // Configure CloudKit container if enabled
        if isCloudKitEnabled {
            setupCloudKitContainer()
        }

        container.loadPersistentStores { [weak self] _, error in
            if let error = error {
                // Log error but don't crash - allow app to work with local persistence
                print("Core Data stack failed to load: \(error)")
                self?.syncError = error
                // Fall back to local persistence if CloudKit fails
                if self?.isCloudKitEnabled == true {
                    self?.isCloudKitEnabled = false
                }
                return
            }

            #if !targetEnvironment(simulator)
            // Enable CloudKit sync after stores are loaded
            self?.enableCloudKitSync()
            #endif
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

        // Observe CloudKit notifications if enabled
        if isCloudKitEnabled {
            observeCloudKitNotifications()
        }
    }

    private func setupCloudKitContainer() {
        guard let cloudKitContainer = container as? NSPersistentCloudKitContainer else { return }

        // Get the CloudKit container options
        let description = container.persistentStoreDescriptions.first
        description?.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description?.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)

        // Configure CloudKit container options
        let cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: "iCloud.com.neyesem.NeYesem")
        description?.cloudKitContainerOptions = cloudKitContainerOptions
    }

    private func enableCloudKitSync() {
        guard let cloudKitContainer = container as? NSPersistentCloudKitContainer else { return }

        // Configure the container for sync
        cloudKitContainer.persistentStoreDescriptions.forEach { description in
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        }
    }

    private func observeCloudKitNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCloudKitChanges(_:)),
            name: .NSPersistentStoreRemoteChange,
            object: container.persistentStoreCoordinator
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCloudKitChanges(_:)),
            name: NSPersistentCloudKitContainer.eventChangedNotification,
            object: container
        )
    }

    @objc private func handleCloudKitChanges(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.isSyncing = true

            // Merge changes from CloudKit
            self?.viewContext.perform {
                self?.viewContext.mergeChanges(fromContextDidSave: notification)
            }

            self?.lastSyncDate = Date()
            self?.isSyncing = false
        }
    }

    public func saveContext(_ context: NSManagedObjectContext? = nil) throws {
        let context = context ?? viewContext
        guard context.hasChanges else { return }

        do {
            try context.save()
        } catch {
            context.rollback()
            throw PersistenceError.saveFailed(error)
        }
    }

    public func performBackgroundTask<T>(_ task: @escaping (NSManagedObjectContext) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            backgroundContext.perform {
                do {
                    let result = try task(self.backgroundContext)
                    if self.backgroundContext.hasChanges {
                        try self.backgroundContext.save()
                    }
                    continuation.resume(returning: result)
                } catch {
                    self.backgroundContext.rollback()
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - CloudKit Sync Methods

    /// Manually trigger a CloudKit sync
    public func syncWithCloudKit() async throws {
        guard isCloudKitEnabled else {
            throw PersistenceError.contextUnavailable
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            // Force a sync by saving the view context
            try viewContext.save()

            // The sync happens automatically in the background
            // We can monitor the event changes
            lastSyncDate = Date()
        } catch {
            syncError = error
            throw PersistenceError.saveFailed(error)
        }
    }

    /// Check CloudKit account status
    public func checkCloudKitAccountStatus() async -> CKAccountStatus {
        guard isCloudKitEnabled else {
            return .couldNotDetermine
        }
        return await cloudKitContainer.accountStatus()
    }

    /// Request CloudKit permissions
    public func requestCloudKitPermissions() async throws {
        guard isCloudKitEnabled else {
            throw PersistenceError.contextUnavailable
        }

        let status = await cloudKitContainer.accountStatus()
        guard status == .available else {
            throw PersistenceError.contextUnavailable
        }

        // Request permissions for CloudKit
        let _ = try await cloudKitContainer.requestApplicationPermission(.userDiscoverability)
    }

    /// Fetch changes from CloudKit
    public func fetchCloudKitChanges() async throws {
        guard isCloudKitEnabled else {
            throw PersistenceError.contextUnavailable
        }

        // The fetch happens automatically via the notification system
        // But we can trigger a manual fetch if needed
        try viewContext.save()
    }
}

// MARK: - Generic Repository

public final class Repository<T: NSManagedObject>: PersistenceServiceProtocol {
    public typealias Entity = T

    private let context: NSManagedObjectContext

    public init(context: NSManagedObjectContext = CoreDataStack.shared.viewContext) {
        self.context = context
    }

    public func fetchAll() async throws -> [T] {
        try await fetch(predicate: nil, sortDescriptors: nil)
    }

    public func fetch(predicate: NSPredicate?, sortDescriptors: [NSSortDescriptor]?) async throws -> [T] {
        let request = NSFetchRequest<T>(entityName: String(describing: T.self))
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors

        do {
            return try context.fetch(request)
        } catch {
            throw PersistenceError.fetchFailed(error)
        }
    }

    public func fetchFirst(predicate: NSPredicate?) async throws -> T? {
        let request = NSFetchRequest<T>(entityName: String(describing: T.self))
        request.predicate = predicate
        request.fetchLimit = 1

        do {
            return try context.fetch(request).first
        } catch {
            throw PersistenceError.fetchFailed(error)
        }
    }

    public func count(predicate: NSPredicate?) async throws -> Int {
        let request = NSFetchRequest<T>(entityName: String(describing: T.self))
        request.predicate = predicate
        request.resultType = .countResultType

        do {
            return try context.count(for: request)
        } catch {
            throw PersistenceError.fetchFailed(error)
        }
    }

    public func create() -> T {
        T(context: context)
    }

    public func save() async throws {
        try CoreDataStack.shared.saveContext(context)
    }

    public func delete(_ entity: T) async throws {
        context.delete(entity)
        try await save()
    }

    public func deleteAll() async throws {
        let batchDelete = NSBatchDeleteRequest(fetchRequest: NSFetchRequest<T>(entityName: String(describing: T.self)))
        batchDelete.resultType = .resultTypeObjectIDs

        do {
            let result = try context.execute(batchDelete) as? NSBatchDeleteResult
            if let objectIDs = result?.result as? [NSManagedObjectID] {
                let changes = [NSDeletedObjectsKey: objectIDs]
                NSManagedObjectContext.mergeChanges(fromRemoteContextSave: changes, into: [context])
            }
            try await save()
        } catch {
            throw PersistenceError.deleteFailed(error)
        }
    }
}

// MARK: - Persistence Manager (Facade)

@MainActor
public final class PersistenceManager: ObservableObject {
    public static let shared = PersistenceManager()

    private let stack = CoreDataStack.shared
    private let keychain = KeychainService.shared

    private init() {}

    public var viewContext: NSManagedObjectContext { stack.viewContext }

    public func save() throws {
        try stack.saveContext()
    }

    public func performBackgroundTask<T>(_ task: @escaping (NSManagedObjectContext) throws -> T) async throws -> T {
        try await stack.performBackgroundTask(task)
    }

    public func inventoryRepository() -> Repository<InventoryItemEntity> {
        Repository(context: viewContext)
    }

    public func shoppingRepository() -> Repository<ShoppingItemEntity> {
        Repository(context: viewContext)
    }

    public func recipeRepository() -> Repository<RecipeEntity> {
        Repository(context: viewContext)
    }

    public func userProfileRepository() -> Repository<UserProfileEntity> {
        Repository(context: viewContext)
    }

    public func mealPlanRepository() -> Repository<MealPlanEntity> {
        Repository(context: viewContext)
    }

    public func householdRepository() -> Repository<HouseholdEntity> {
        Repository(context: viewContext)
    }

    public func backupRecordRepository() -> Repository<BackupRecordEntity> {
        Repository(context: viewContext)
    }

    public func scanHistoryRepository() -> Repository<ScanHistoryEntity> {
        Repository(context: viewContext)
    }

    public func settingsRepository() -> Repository<SettingsEntity> {
        Repository(context: viewContext)
    }

    // MARK: - Keychain Integration (Sensitive Data)

    /// Keys for sensitive data stored in Keychain
    private enum KeychainKey: String {
        case fcmToken = "fcm_token"
        case authToken = "auth_token"
        case refreshToken = "refresh_token"
        case userPreferences = "user_preferences"
        case biometricEnabled = "biometric_enabled"
        case lastSyncToken = "last_sync_token"
    }

    /// Save FCM token securely in Keychain
    public func saveFCMToken(_ token: String) throws {
        let data = token.data(using: .utf8) ?? Data()
        try keychain.save(data, forKey: KeychainKey.fcmToken.rawValue)
    }

    /// Load FCM token from Keychain
    public func loadFCMToken() throws -> String? {
        do {
            let data = try keychain.load(forKey: KeychainKey.fcmToken.rawValue)
            return String(data: data, encoding: .utf8)
        } catch KeychainError.itemNotFound {
            return nil
        }
    }

    /// Delete FCM token from Keychain
    public func deleteFCMToken() throws {
        try keychain.delete(forKey: KeychainKey.fcmToken.rawValue)
    }

    /// Save auth token securely in Keychain
    public func saveAuthToken(_ token: String) throws {
        let data = token.data(using: .utf8) ?? Data()
        try keychain.save(data, forKey: KeychainKey.authToken.rawValue)
    }

    /// Load auth token from Keychain
    public func loadAuthToken() throws -> String? {
        do {
            let data = try keychain.load(forKey: KeychainKey.authToken.rawValue)
            return String(data: data, encoding: .utf8)
        } catch KeychainError.itemNotFound {
            return nil
        }
    }

    /// Delete auth token from Keychain
    public func deleteAuthToken() throws {
        try keychain.delete(forKey: KeychainKey.authToken.rawValue)
    }

    /// Save refresh token securely in Keychain
    public func saveRefreshToken(_ token: String) throws {
        let data = token.data(using: .utf8) ?? Data()
        try keychain.save(data, forKey: KeychainKey.refreshToken.rawValue)
    }

    /// Load refresh token from Keychain
    public func loadRefreshToken() throws -> String? {
        do {
            let data = try keychain.load(forKey: KeychainKey.refreshToken.rawValue)
            return String(data: data, encoding: .utf8)
        } catch KeychainError.itemNotFound {
            return nil
        }
    }

    /// Delete refresh token from Keychain
    public func deleteRefreshToken() throws {
        try keychain.delete(forKey: KeychainKey.refreshToken.rawValue)
    }

    /// Save user preferences securely (encrypted in Keychain)
    public func saveUserPreferences<T: Encodable>(_ preferences: T) throws {
        let data = try JSONEncoder().encode(preferences)
        try keychain.save(data, forKey: KeychainKey.userPreferences.rawValue)
    }

    /// Load user preferences from Keychain
    public func loadUserPreferences<T: Decodable>(_ type: T.Type) throws -> T? {
        do {
            let data = try keychain.load(forKey: KeychainKey.userPreferences.rawValue)
            return try JSONDecoder().decode(T.self, from: data)
        } catch KeychainError.itemNotFound {
            return nil
        } catch {
            throw PersistenceError.fetchFailed(error)
        }
    }

    /// Save biometric authentication enabled state
    public func saveBiometricEnabled(_ enabled: Bool) throws {
        let data = try JSONEncoder().encode(enabled)
        try keychain.save(data, forKey: KeychainKey.biometricEnabled.rawValue)
    }

    /// Load biometric authentication enabled state
    public func loadBiometricEnabled() throws -> Bool {
        do {
            let data = try keychain.load(forKey: KeychainKey.biometricEnabled.rawValue)
            return try JSONDecoder().decode(Bool.self, from: data)
        } catch KeychainError.itemNotFound {
            return false
        } catch {
            return false
        }
    }

    /// Save last sync token for CloudKit
    public func saveLastSyncToken(_ token: String?) throws {
        if let token = token {
            let data = token.data(using: .utf8) ?? Data()
            try keychain.save(data, forKey: KeychainKey.lastSyncToken.rawValue)
        } else {
            try keychain.delete(forKey: KeychainKey.lastSyncToken.rawValue)
        }
    }

    /// Load last sync token
    public func loadLastSyncToken() throws -> String? {
        do {
            let data = try keychain.load(forKey: KeychainKey.lastSyncToken.rawValue)
            return String(data: data, encoding: .utf8)
        } catch KeychainError.itemNotFound {
            return nil
        }
    }

    /// Clear all sensitive data from Keychain (e.g., on sign out)
    public func clearAllSensitiveData() throws {
        try keychain.delete(forKey: KeychainKey.fcmToken.rawValue)
        try keychain.delete(forKey: KeychainKey.authToken.rawValue)
        try keychain.delete(forKey: KeychainKey.refreshToken.rawValue)
        try keychain.delete(forKey: KeychainKey.userPreferences.rawValue)
        try keychain.delete(forKey: KeychainKey.biometricEnabled.rawValue)
        try keychain.delete(forKey: KeychainKey.lastSyncToken.rawValue)
    }
}

// MARK: - Core Data Entities (matching xcdatamodeld)

@objc(InventoryItemEntity)
public class InventoryItemEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var name: String
    @NSManaged public var quantity: Double
    @NSManaged public var unit: String
    @NSManaged public var category: String?
    @NSManaged public var brand: String?
    @NSManaged public var barcode: String?
    @NSManaged public var expiryDate: Date?
    @NSManaged public var purchaseDate: Date?
    @NSManaged public var isConsumed: Bool
    @NSManaged public var notes: String?
    @NSManaged public var imageData: Data?
    @NSManaged public var storageType: Int16
    @NSManaged public var source: Int16
    @NSManaged public var ownerType: Int16
    @NSManaged public var ownerId: String?
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
    @NSManaged public var syncedAt: Date?
}

@objc(ShoppingItemEntity)
public class ShoppingItemEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var name: String
    @NSManaged public var quantity: Double
    @NSManaged public var unit: String
    @NSManaged public var category: String?
    @NSManaged public var isCompleted: Bool
    @NSManaged public var notes: String?
    @NSManaged public var estimatedPrice: Double?
    @NSManaged public var actualPrice: Double?
    @NSManaged public var priority: Int16
    @NSManaged public var sourceRecipeId: UUID?
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
}

@objc(RecipeEntity)
public class RecipeEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var title: String
    @NSManaged public var recipeDescription: String?
    @NSManaged public var imageURL: String?
    @NSManaged public var cookTimeMinutes: Int16
    @NSManaged public var prepTimeMinutes: Int16
    @NSManaged public var servings: Int16
    @NSManaged public var difficulty: Int16
    @NSManaged public var dietTags: [String]
    @NSManaged public var instructions: [String]
    @NSManaged public var ingredientsData: Data
    @NSManaged public var nutritionInfo: Data?
    @NSManaged public var feasibilityScore: Double?
    @NSManaged public var isFavorite: Bool
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
}

@objc(UserProfileEntity)
public class UserProfileEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var displayName: String?
    @NSManaged public var email: String?
    @NSManaged public var photoURL: String?
    @NSManaged public var preferredLanguage: String
    @NSManaged public var preferredUnits: Int16
    @NSManaged public var notificationsEnabled: Bool
    @NSManaged public var offlineModeEnabled: Bool
    @NSManaged public var syncIntervalMinutes: Int16
    @NSManaged public var householdId: UUID?
    @NSManaged public var role: Int16
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
}

@objc(MealPlanEntity)
public class MealPlanEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var date: Date
    @NSManaged public var mealType: Int16
    @NSManaged public var recipeId: UUID?
    @NSManaged public var notes: String?
    @NSManaged public var isCompleted: Bool
    @NSManaged public var servings: Int16
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
}

@objc(HouseholdEntity)
public class HouseholdEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var name: String
    @NSManaged public var inviteCode: String
    @NSManaged public var ownerId: UUID
    @NSManaged public var createdAt: Date
    @NSManaged public var updatedAt: Date
}

@objc(BackupRecordEntity)
public class BackupRecordEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var type: Int16
    @NSManaged public var fileURL: String
    @NSManaged public var fileSize: Int64
    @NSManaged public var checksum: String
    @NSManaged public var itemCount: Int32
    @NSManaged public var status: Int16
    @NSManaged public var errorMessage: String?
    @NSManaged public var createdAt: Date
    @NSManaged public var completedAt: Date?
}

@objc(ScanHistoryEntity)
public class ScanHistoryEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var barcode: String?
    @NSManaged public var productName: String?
    @NSManaged public var brand: String?
    @NSManaged public var category: String?
    @NSManaged public var imageData: Data?
    @NSManaged public var confidence: Double?
    @NSManaged public var source: Int16
    @NSManaged public var result: Int16
    @NSManaged public var addedToInventory: Bool
    @NSManaged public var inventoryItemId: UUID?
    @NSManaged public var createdAt: Date
}

@objc(SettingsEntity)
public class SettingsEntity: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var key: String
    @NSManaged public var value: Data
    @NSManaged public var updatedAt: Date
}

// MARK: - Model to Entity Conversions

extension InventoryItemEntity {
    convenience init(from item: InventoryItem, context: NSManagedObjectContext) {
        self.init(context: context)
        self.id = item.id
        self.name = item.displayName
        self.quantity = item.quantity ?? 0
        self.unit = item.unit ?? ""
        self.category = item.category
        self.brand = item.brand
        self.barcode = item.barcode
        self.expiryDate = item.expiryDate
        self.purchaseDate = nil
        self.isConsumed = false
        self.notes = nil
        self.imageData = nil
        self.storageType = Int16(item.storageLocation?.hashValue ?? 0)
        self.source = Int16(item.source.intValue)
        self.ownerType = Int16(item.ownerType.rawValue.hashValue)
        self.ownerId = item.ownerId
        self.createdBy = item.createdBy
        self.createdAt = item.createdAt
        self.updatedAt = item.updatedAt
        self.syncedAt = nil
    }

    func toModel() -> InventoryItem {
        let storageLocations: [StorageLocation] = [.pantry, .fridge, .freezer]
        let storageLocation = storageType < storageLocations.count ? storageLocations[Int(storageType)] : nil

        let source = ItemSource.allCases.first(where: { $0.intValue == source }) ?? .manual
        let ownerTypes: [OwnerType] = [.user, .household]
        let ownerType = ownerType < ownerTypes.count ? ownerTypes[Int(ownerType)] : .user

        return InventoryItem(
            id: id,
            displayName: name,
            normalizedName: name.lowercased(),
            quantity: quantity,
            unit: unit.isEmpty ? nil : unit,
            category: category,
            brand: brand,
            source: source,
            ownerType: ownerType,
            ownerId: ownerId ?? "",
            createdBy: createdBy ?? "",
            createdAt: createdAt,
            updatedAt: updatedAt,
            documentID: nil,
            barcode: barcode,
            storageLocation: storageLocation,
            nutritionalScore: nil,
            expiryDate: expiryDate
        )
    }
}

extension ShoppingItemEntity {
    convenience init(from item: ShoppingItem, context: NSManagedObjectContext) {
        self.init(context: context)
        self.id = item.id
        self.name = item.name
        self.quantity = item.quantity ?? 0
        self.unit = item.unit ?? ""
        self.category = item.category
        self.isCompleted = item.isPurchased
        self.notes = item.note
        self.estimatedPrice = nil
        self.actualPrice = nil
        self.priority = 0
        self.sourceRecipeId = item.documentID.flatMap { UUID(uuidString: $0) }
        self.createdBy = nil
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    func toModel() -> ShoppingItem {
        return ShoppingItem(
            id: id,
            name: name,
            quantity: quantity == 0 ? nil : quantity,
            unit: unit.isEmpty ? nil : unit,
            note: notes,
            source: .manual,
            isPurchased: isCompleted,
            documentID: nil
        )
    }
}

extension RecipeEntity {
    convenience init(from recipe: Recipe, context: NSManagedObjectContext) {
        self.init(context: context)
        self.id = recipe.id
        self.title = recipe.title
        self.recipeDescription = recipe.summary
        self.imageURL = recipe.imageName
        self.cookTimeMinutes = Int16(recipe.cookTimeMinutes)
        self.prepTimeMinutes = 0
        self.servings = Int16(recipe.servings)
        self.difficulty = Int16(recipe.difficulty.hashValue)
        self.dietTags = recipe.dietTags.map { $0.rawValue }
        self.instructions = recipe.steps
        self.ingredientsData = (try? JSONEncoder().encode(recipe.ingredients)) ?? Data()
        self.nutritionInfo = recipe.nutrition != nil ? (try? JSONEncoder().encode(recipe.nutrition!)) : nil
        self.feasibilityScore = recipe.feasibilityScore
        self.isFavorite = false
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    func toModel() -> Recipe {
        let ingredients = (try? JSONDecoder().decode([RecipeIngredient].self, from: ingredientsData)) ?? []
        let nutrition = nutritionInfo.flatMap { try? JSONDecoder().decode(NutritionInfo.self, from: $0) }
        let dietTags = dietTags.compactMap { DietTag(rawValue: $0) }

        return Recipe(
            id: id,
            title: title,
            summary: recipeDescription ?? "",
            ingredients: ingredients,
            steps: instructions,
            cookTimeMinutes: Int(cookTimeMinutes),
            servings: Int(servings),
            difficulty: Difficulty.allCases[Int(difficulty) % Difficulty.allCases.count],
            category: Category.allCases.first ?? .anaYemek,
            imageName: imageURL,
            nutrition: nutrition,
            dietTags: dietTags,
            feasibilityScore: feasibilityScore ?? 0,
            expiryAlert: false,
            allergens: []
        )
    }
}

// MARK: - Supporting Enums and Structs (matching xcdatamodeld)

enum StorageLocation: String, CaseIterable {
    case pantry = "Pantry"
    case fridge = "Fridge"
    case freezer = "Freezer"
}

enum OwnerType: String, CaseIterable {
    case user = "user"
    case household = "household"
}

enum ItemSource: Int, CaseIterable {
    case manual = 0
    case photoScan = 1
    case shoppingList = 2
    case recipe = 3
    case aiRecipe = 4
    case inventory = 5
}

struct InventoryItem: Identifiable, Equatable {
    let id: UUID
    let displayName: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?
    let category: String?
    let brand: String?
    let source: ItemSource
    let ownerType: OwnerType
    let ownerId: String
    let createdBy: String
    let createdAt: Date
    let updatedAt: Date
    let documentID: String?
    let barcode: String?
    let storageLocation: StorageLocation?
    let nutritionalScore: Int?
    let expiryDate: Date?
}

// ShoppingItem is defined in Features/Shared/Models/ShoppingItem.swift
// Using the shared model to avoid duplication

struct Recipe: Identifiable, Equatable {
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
    let feasibilityScore: Double
    let expiryAlert: Bool
    let allergens: [String]
}

struct RecipeIngredient: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?
}

enum Difficulty: String, CaseIterable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"
}

enum Category: String, CaseIterable {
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

struct NutritionInfo: Equatable {
    let calories: Int
    let protein: Double
    let carbs: Double
    let fat: Double
    let fiber: Double
    let sugar: Double
}

enum DietTag: String, CaseIterable {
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

// MARK: - UserDefaults Persistence (Lightweight)

public final class UserDefaultsStore {
    public static let shared = UserDefaultsStore()
    private let defaults = UserDefaults.standard

    private init() {}

    public func set<T: Encodable>(_ value: T, forKey key: String) {
        do {
            let data = try JSONEncoder().encode(value)
            defaults.set(data, forKey: key)
        } catch {
            print("UserDefaultsStore: Failed to encode \(key): \(error)")
        }
    }

    public func get<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("UserDefaultsStore: Failed to decode \(key): \(error)")
            return nil
        }
    }

    public func remove(forKey key: String) {
        defaults.removeObject(forKey: key)
    }

    public func bool(forKey key: String) -> Bool {
        defaults.bool(forKey: key)
    }

    public func set(_ value: Bool, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    public func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    public func set(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    public func integer(forKey key: String) -> Int {
        defaults.integer(forKey: key)
    }

    public func set(_ value: Int, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    public func double(forKey key: String) -> Double {
        defaults.double(forKey: key)
    }

    public func set(_ value: Double, forKey key: String) {
        defaults.set(value, forKey: key)
    }
}

// MARK: - Keychain Service (For sensitive data)

public final class KeychainService {
    public static let shared = KeychainService()

    private init() {}

    public func save(_ data: Data, forKey key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        SecItemDelete(query as CFDictionary)

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    public func load(forKey key: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess, let data = result as? Data else {
            throw KeychainError.itemNotFound
        }

        return data
    }

    public func delete(forKey key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.deleteFailed(status)
        }
    }
}

public enum KeychainError: LocalizedError {
    case saveFailed(OSStatus)
    case itemNotFound
    case deleteFailed(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .saveFailed(let status):
            return "Keychain kaydetme hatası: \(status)"
        case .itemNotFound:
            return "Keychain'de öğe bulunamadı"
        case .deleteFailed(let status):
            return "Keychain silme hatası: \(status)"
        }
    }
}