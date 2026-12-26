import Foundation
import NeYesemCore
import Observation
import os
import UIKit

// MARK: - Persistence

/// Storage for the recipe library (collections, notes, custom recipes). Local only for now;
/// a cloud sync can exchange whole `RecipeLibrarySnapshot` values on top of it later.
protocol RecipeLibraryPersistence: Sendable {
    func load() throws -> RecipeLibrarySnapshot
    func save(_ snapshot: RecipeLibrarySnapshot) throws
}

/// JSON in Application Support, written atomically. Unknown or broken entries are dropped by the
/// tolerant `RecipeLibrarySnapshot` decoder instead of failing the whole file.
struct FileRecipeLibraryPersistence: RecipeLibraryPersistence {
    let fileURL: URL

    init(fileURL: URL = FileRecipeLibraryPersistence.defaultURL) {
        self.fileURL = fileURL
    }

    static var defaultURL: URL {
        RecipePhotoStore.applicationSupport.appendingPathComponent("recipe-library.json")
    }

    func load() throws -> RecipeLibrarySnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.kitchen.decode(RecipeLibrarySnapshot.self, from: data)
    }

    func save(_ snapshot: RecipeLibrarySnapshot) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// In-memory library for UI tests and previews.
final class InMemoryRecipeLibraryPersistence: RecipeLibraryPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: RecipeLibrarySnapshot

    init(_ snapshot: RecipeLibrarySnapshot = .empty) {
        self.snapshot = snapshot
    }

    func load() throws -> RecipeLibrarySnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    func save(_ snapshot: RecipeLibrarySnapshot) throws {
        lock.lock()
        defer { lock.unlock() }
        self.snapshot = snapshot
    }
}

/// Custom recipe photos as JPEG files named after the recipe id.
struct RecipePhotoStore: Sendable {
    let directory: URL

    static var applicationSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
    }

    static var defaultDirectory: URL {
        applicationSupport.appendingPathComponent("RecipePhotos", isDirectory: true)
    }

    /// Fresh, empty folder for one UI-test run.
    static func makeForUITesting() -> RecipePhotoStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecipePhotos-uitesting", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
        return RecipePhotoStore(directory: directory)
    }

    func url(for recipeId: String) -> URL {
        // Ids are "custom-<uuid>"; anything else is reduced to safe characters.
        let safe = recipeId.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        return directory.appendingPathComponent("\(safe).jpg")
    }

    func save(_ jpeg: Data, for recipeId: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try jpeg.write(to: url(for: recipeId), options: [.atomic, .completeFileProtection])
    }

    func image(for recipeId: String) -> UIImage? {
        let fileURL = url(for: recipeId)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return UIImage(contentsOfFile: fileURL.path)
    }

    func delete(for recipeId: String) throws {
        let fileURL = url(for: recipeId)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        try FileManager.default.removeItem(at: fileURL)
    }
}

// MARK: - Library

/// The user's recipe library: favorites, collections, private notes and self-written recipes.
///
/// Favorites stay in `KitchenStore.preferences.favoriteRecipeIds` (already synced with the
/// kitchen and used by Home and the recipe filters); the library reads and toggles them there so
/// there is a single favorites list. Everything else lives in one `RecipeLibrarySnapshot`; every
/// change goes through `commit`, the single place a future cloud sync would hook into.
@MainActor
@Observable
final class RecipeLibrary {
    private(set) var snapshot: RecipeLibrarySnapshot = .empty
    /// Human-readable problem to show in UI; never a raw error.
    var userMessage: String?
    /// Bumped whenever a photo changes so views re-read `photo(for:)`.
    private(set) var photoRevision = 0

    private let store: KitchenStore
    private let persistence: any RecipeLibraryPersistence
    private let photos: RecipePhotoStore
    private let now: () -> Date
    private var unreadable = false
    private let photoCache = NSCache<NSString, UIImage>()
    private let logger = Logger(subsystem: "com.neyesem.app", category: "RecipeLibrary")

    init(
        store: KitchenStore,
        persistence: any RecipeLibraryPersistence,
        photos: RecipePhotoStore = RecipePhotoStore(directory: RecipePhotoStore.defaultDirectory),
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.persistence = persistence
        self.photos = photos
        self.now = now
        do {
            snapshot = try persistence.load()
        } catch {
            logger.error("Library load failed: \(String(describing: error), privacy: .private)")
            unreadable = true
            userMessage = String(appLocalized: "Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
        }
    }

    /// Production library on disk, or a clean in-memory one under `-uiTesting`.
    static func makeDefault(store: KitchenStore) -> RecipeLibrary {
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return RecipeLibrary(
                store: store,
                persistence: InMemoryRecipeLibraryPersistence(),
                photos: RecipePhotoStore.makeForUITesting()
            )
        }
        return RecipeLibrary(store: store, persistence: FileRecipeLibraryPersistence())
    }

    // MARK: Lookup

    var collections: [RecipeCollection] { snapshot.collections }
    var customRecipes: [Recipe] { snapshot.customRecipes }

    /// Catalog, saved AI and custom recipes with the given id.
    func recipe(id: String) -> Recipe? {
        if let custom = snapshot.customRecipe(id: id) { return custom }
        return store.allRecipes.first { $0.id == id }
    }

    /// Resolves ids in order, skipping recipes that no longer exist.
    func recipes(for ids: [String]) -> [Recipe] {
        let known = Dictionary(
            (store.allRecipes + snapshot.customRecipes).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return ids.compactMap { known[$0] }
    }

    func isCustom(_ recipe: Recipe) -> Bool {
        snapshot.customRecipe(id: recipe.id) != nil
    }

    // MARK: Favorites (the implicit "Favoriler" collection)

    var favoriteIDs: [String] { store.preferences.favoriteRecipeIds }

    /// Newest favorite first.
    var favoriteRecipes: [Recipe] { recipes(for: Array(favoriteIDs.reversed())) }

    func isFavorite(_ recipe: Recipe) -> Bool {
        store.isFavorite(recipe)
    }

    func toggleFavorite(_ recipe: Recipe) {
        store.toggleFavorite(recipe)
    }

    // MARK: Collections

    func collection(id: UUID) -> RecipeCollection? {
        snapshot.collection(id: id)
    }

    func recipes(in collection: RecipeCollection) -> [Recipe] {
        recipes(for: Array(collection.recipeIds.reversed()))
    }

    func isNameTaken(_ name: String, excluding id: UUID? = nil) -> Bool {
        snapshot.isNameTaken(name, excluding: id)
    }

    /// Creates a collection, optionally with a first recipe. Returns `nil` for an empty or used name.
    @discardableResult
    func createCollection(name: String, emoji: String, adding recipe: Recipe? = nil) -> RecipeCollection? {
        guard let result = snapshot.addingCollection(
            name: name,
            emoji: emoji,
            recipeIds: recipe.map { [$0.id] } ?? [],
            at: now()
        ) else { return nil }
        guard commit(result.snapshot) else { return nil }
        return result.collection
    }

    func renameCollection(_ collection: RecipeCollection, to name: String, emoji: String) {
        commit(snapshot.renamingCollection(id: collection.id, to: name, emoji: emoji))
    }

    func deleteCollection(_ collection: RecipeCollection) {
        commit(snapshot.removingCollection(id: collection.id))
    }

    func contains(_ recipe: Recipe, in collection: RecipeCollection) -> Bool {
        snapshot.collection(id: collection.id)?.contains(recipe.id) ?? false
    }

    func toggle(_ recipe: Recipe, in collection: RecipeCollection) {
        commit(snapshot.togglingMembership(recipeId: recipe.id, collection: collection.id))
    }

    func remove(_ recipe: Recipe, from collection: RecipeCollection) {
        commit(snapshot.removing(recipeId: recipe.id, fromCollection: collection.id))
    }

    // MARK: Notes

    func note(for recipe: Recipe) -> RecipeNote? {
        snapshot.note(for: recipe.id)
    }

    func setNote(_ text: String, rating: Int?, for recipe: Recipe) {
        commit(snapshot.settingNote(text: text, rating: rating, for: recipe.id, at: now()))
    }

    // MARK: Custom recipes

    /// Saves a new or edited custom recipe. `photo` is JPEG data; pass `removePhoto` to drop it.
    @discardableResult
    func saveCustomRecipe(_ recipe: Recipe, photo: Data? = nil, removePhoto: Bool = false) -> Bool {
        guard RecipeLibrarySnapshot.isCustomRecipeId(recipe.id),
              commit(snapshot.upsertingCustomRecipe(recipe)) else { return false }
        if let photo {
            return storePhoto(photo, for: recipe.id)
        } else if removePhoto {
            return deletePhoto(for: recipe.id)
        }
        return true
    }

    /// Deletes the recipe with its photo, note, favorite mark and collection memberships.
    func deleteCustomRecipe(_ recipe: Recipe) {
        guard isCustom(recipe) else { return }
        guard commit(snapshot.removingCustomRecipe(id: recipe.id)) else { return }
        if store.isFavorite(recipe) { store.toggleFavorite(recipe) }
        deletePhoto(for: recipe.id)
    }

    // MARK: Photos

    func photo(for recipe: Recipe) -> UIImage? {
        _ = photoRevision
        guard isCustom(recipe) else { return nil }
        let key = recipe.id as NSString
        if let cached = photoCache.object(forKey: key) { return cached }
        guard let image = photos.image(for: recipe.id) else { return nil }
        photoCache.setObject(image, forKey: key)
        return image
    }

    private func storePhoto(_ jpeg: Data, for recipeId: String) -> Bool {
        do {
            try photos.save(jpeg, for: recipeId)
        } catch {
            logger.error("Photo save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Fotoğraf kaydedilemedi. Lütfen tekrar dene.")
            return false
        }
        photoCache.removeObject(forKey: recipeId as NSString)
        photoRevision += 1
        return true
    }

    @discardableResult
    private func deletePhoto(for recipeId: String) -> Bool {
        do {
            try photos.delete(for: recipeId)
        } catch {
            userMessage = String(appLocalized: "Kayıt silinemedi. Tekrar dene.")
            return false
        }
        photoCache.removeObject(forKey: recipeId as NSString)
        photoRevision += 1
        return true
    }

    // MARK: Saving

    /// Replaces the whole library, e.g. with a merged copy from a future cloud sync.
    func replace(with newSnapshot: RecipeLibrarySnapshot) {
        commit(newSnapshot)
    }

    /// Publish the new library only when the write has succeeded.
    @discardableResult
    private func commit(_ newSnapshot: RecipeLibrarySnapshot) -> Bool {
        guard !unreadable else {
            userMessage = String(appLocalized: "Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
            return false
        }
        guard newSnapshot != snapshot else { return true }
        do {
            try persistence.save(newSnapshot)
            snapshot = newSnapshot
            return true
        } catch {
            logger.error("Library save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Değişiklik kaydedilemedi. Lütfen tekrar dene.")
            return false
        }
    }
}
