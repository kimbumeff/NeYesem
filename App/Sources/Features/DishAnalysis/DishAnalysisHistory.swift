import Foundation
import ImageIO
import NeYesemCore
import Observation
import os
import UIKit

/// One saved dish analysis. The photo thumbnail lives next to the JSON, named after `id`.
struct DishAnalysisRecord: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let createdAt: Date
    let analysis: DishAnalysis
}

// MARK: - Persistence

protocol DishAnalysisPersistence: Sendable {
    func load() throws -> [DishAnalysisRecord]
    func save(_ records: [DishAnalysisRecord]) throws
}

/// JSON in Application Support, written atomically; device only.
struct FileDishAnalysisPersistence: DishAnalysisPersistence {
    let fileURL: URL

    static var defaultURL: URL {
        RecipePhotoStore.applicationSupport.appendingPathComponent("dish-analyses.json")
    }

    func load() throws -> [DishAnalysisRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.kitchen.decode([DishAnalysisRecord].self, from: data)
    }

    func save(_ records: [DishAnalysisRecord]) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder.kitchen.encode(records)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// For UI tests (`-uiTesting`) and previews.
final class InMemoryDishAnalysisPersistence: DishAnalysisPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var records: [DishAnalysisRecord] = []

    func load() throws -> [DishAnalysisRecord] {
        lock.lock()
        defer { lock.unlock() }
        return records
    }

    func save(_ records: [DishAnalysisRecord]) throws {
        lock.lock()
        defer { lock.unlock() }
        self.records = records
    }
}

/// Small JPEG thumbnails (long edge ≤ 400 px) named after the record id.
struct DishThumbnailStore: Sendable {
    static let maxPixelSize = 400
    static let quality: CGFloat = 0.7

    let directory: URL

    static var defaultDirectory: URL {
        RecipePhotoStore.applicationSupport.appendingPathComponent("DishThumbnails", isDirectory: true)
    }

    static func makeForUITesting() -> DishThumbnailStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("DishThumbnails-uitesting", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
        return DishThumbnailStore(directory: directory)
    }

    func url(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).jpg")
    }

    func save(_ jpeg: Data, for id: UUID) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try jpeg.write(to: url(for: id), options: [.atomic, .completeFileProtection])
    }

    func image(for id: UUID) -> UIImage? {
        let fileURL = url(for: id)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return UIImage(contentsOfFile: fileURL.path)
    }

    func delete(for id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }

    /// Any image data → JPEG with the long edge ≤ `maxPixelSize`, orientation applied.
    static func thumbnail(from imageData: Data) -> Data? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(imageData as CFData, sourceOptions as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: quality)
    }
}

// MARK: - History

/// "Geçmiş analizler": newest first, at most `maxRecords`. Owned by `DishAnalysisView`
/// (loaded lazily), so it needs no app-level wiring.
@MainActor
@Observable
final class DishAnalysisHistory {
    static let maxRecords = 30

    private(set) var records: [DishAnalysisRecord] = []
    /// Bumped when thumbnails change so views re-read them.
    private(set) var thumbnailRevision = 0
    var userMessage: String?

    private let persistence: any DishAnalysisPersistence
    private let thumbnails: DishThumbnailStore
    private let now: () -> Date
    private var hasLoaded = false
    private let cache = NSCache<NSString, UIImage>()
    private let logger = Logger(subsystem: "com.neyesem.app", category: "DishAnalysisHistory")

    init(persistence: any DishAnalysisPersistence, thumbnails: DishThumbnailStore, now: @escaping () -> Date = Date.init) {
        self.persistence = persistence
        self.thumbnails = thumbnails
        self.now = now
    }

    /// One in-memory history per UI-test run (views may be re-created; the thumbnails folder must
    /// only be wiped once).
    private static var uiTestingInstance: DishAnalysisHistory?

    /// On disk, or in memory under `-uiTesting`. Cheap: nothing is read until `loadIfNeeded()`.
    static func makeDefault() -> DishAnalysisHistory {
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            if let existing = uiTestingInstance { return existing }
            let created = DishAnalysisHistory(persistence: InMemoryDishAnalysisPersistence(), thumbnails: .makeForUITesting())
            uiTestingInstance = created
            return created
        }
        return DishAnalysisHistory(
            persistence: FileDishAnalysisPersistence(fileURL: FileDishAnalysisPersistence.defaultURL),
            thumbnails: DishThumbnailStore(directory: DishThumbnailStore.defaultDirectory)
        )
    }

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        do {
            records = try persistence.load().sorted { $0.createdAt > $1.createdAt }
        } catch {
            logger.error("Dish history load failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Geçmiş analizlerin okunamadı. Yenileri güvenle kaydedilecek.")
        }
    }

    /// Saves the analysis with a small thumbnail of `photo` (any image data). Returns the record.
    @discardableResult
    func add(_ analysis: DishAnalysis, photo: Data?) async -> DishAnalysisRecord {
        loadIfNeeded()
        let record = DishAnalysisRecord(id: UUID(), createdAt: now(), analysis: analysis)
        if let photo {
            let thumbnail = await Task.detached(priority: .utility) { DishThumbnailStore.thumbnail(from: photo) }.value
            if let thumbnail {
                do {
                    try thumbnails.save(thumbnail, for: record.id)
                } catch {
                    logger.error("Dish thumbnail save failed: \(String(describing: error), privacy: .private)")
                }
            }
        }
        let kept = Array(([record] + records).prefix(Self.maxRecords))
        for dropped in records where !kept.contains(where: { $0.id == dropped.id }) {
            thumbnails.delete(for: dropped.id)
        }
        commit(kept)
        thumbnailRevision += 1
        return record
    }

    func delete(_ record: DishAnalysisRecord) {
        thumbnails.delete(for: record.id)
        cache.removeObject(forKey: record.id.uuidString as NSString)
        commit(records.filter { $0.id != record.id })
        thumbnailRevision += 1
    }

    func thumbnail(for record: DishAnalysisRecord) -> UIImage? {
        _ = thumbnailRevision
        let key = record.id.uuidString as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = thumbnails.image(for: record.id) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    private func commit(_ newRecords: [DishAnalysisRecord]) {
        records = newRecords
        do {
            try persistence.save(newRecords)
        } catch {
            logger.error("Dish history save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Analiz geçmişe kaydedilemedi.")
        }
    }
}
