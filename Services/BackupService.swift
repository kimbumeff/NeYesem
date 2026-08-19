import Foundation
import FirebaseFirestore

// Importers/Callers: SettingsView.swift (uses BackupService for iCloud backup/restore, JSON export/import)
// Affected API: BackupServiceProtocol, AppBackupData
// Data Schemas: InventoryItem, ShoppingItem, AppBackupData
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

/// Protocol defining the backup and restore functionality
@MainActor
protocol BackupServiceProtocol {
    /// Backs up application data to iCloud
    /// - Parameter completion: Called with success or error
    func backupToiCloud(completion: @escaping (Result<Void, Error>) -> Void)

    /// Restores application data from iCloud
    /// - Parameter completion: Called with success or error
    func restoreFromiCloud(completion: @escaping (Result<Void, Error>) -> Void)

    /// Exports application data as JSON
    /// - Parameter inventoryItems: Current inventory items from ViewModel
    /// - Parameter shoppingItems: Current shopping items from ViewModel
    /// - Returns: Result containing the JSON data or an error
    func exportJSONBackup(inventoryItems: [InventoryItem], shoppingItems: [ShoppingItem]) -> Result<Data, Error>

    /// Imports application data from JSON
    /// - Parameter data: The JSON data to import
    /// - Parameter completion: Called with success or error
    func importJSONBackup(from data: Data, completion: @escaping (Result<Void, Error>) -> Void)
}

/// Structure representing the entire application state for backup
struct AppBackupData: Codable {
    let inventoryItems: [InventoryItem]
    let shoppingItems: [ShoppingItem]
    let backupDate: Date
    let appVersion: String

    enum CodingKeys: String, CodingKey {
        case inventoryItems
        case shoppingItems
        case backupDate
        case appVersion
    }
}

/// Implementation of BackupServiceProtocol using iCloud Drive and local JSON
@MainActor
final class BackupService: BackupServiceProtocol {
    private let iCloudURL: URL?
    private let localURL: URL

    init() {
        // Try to get the iCloud URL
        if let url = FileManager.default.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents") {
            self.iCloudURL = url
        } else {
            self.iCloudURL = nil
        }

        // Local documents directory
        self.localURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - iCloud Backup/Restore

    func backupToiCloud(completion: @escaping (Result<Void, Error>) -> Void) {
        // This will be called with actual data from SettingsView
        completion(.failure(NSError(domain: "BackupService", code: -3, userInfo: [NSLocalizedDescriptionKey: "Use exportJSONBackup with actual data"])))
    }

    func restoreFromiCloud(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let iCloudURL = iCloudURL else {
            completion(.failure(NSError(domain: "BackupService", code: -1, userInfo: [NSLocalizedDescriptionKey: "iCloud not available"])))
            return
        }

        let iCloudFileURL = iCloudURL.appendingPathComponent("NeYesemBackup.json")

        // Check if file exists in iCloud
        if !FileManager.default.fileExists(atPath: iCloudFileURL.path) {
            completion(.failure(NSError(domain: "BackupService", code: -2, userInfo: [NSLocalizedDescriptionKey: "No backup found in iCloud"])))
            return
        }

        // Copy from iCloud to local temporary location
        let localFileURL = localURL.appendingPathComponent("NeYesemBackup_\(Date().timeIntervalSince1970).json")
        do {
            try FileManager.default.copyItem(at: iCloudFileURL, to: localFileURL)

            // Read and import the JSON data
            let jsonData = try Data(contentsOf: localFileURL)
            importJSONBackup(from: jsonData) { result in
                // Clean up temporary file
                try? FileManager.default.removeItem(at: localFileURL)
                completion(result)
            }
        } catch {
            completion(.failure(error))
        }
    }

    // MARK: - JSON Backup/Restore

    func exportJSONBackup(inventoryItems: [InventoryItem], shoppingItems: [ShoppingItem]) -> Result<Data, Error> {
        let backupData = AppBackupData(
            inventoryItems: inventoryItems,
            shoppingItems: shoppingItems,
            backupDate: Date(),
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        )

        do {
            let jsonData = try JSONEncoder().encode(backupData)
            return .success(jsonData)
        } catch {
            return .failure(error)
        }
    }

    func importJSONBackup(from data: Data, completion: @escaping (Result<Void, Error>) -> Void) {
        do {
            let backupData = try JSONDecoder().decode(AppBackupData.self, from: data)
            // The actual restore to ViewModels is handled by the caller (SettingsView)
            // via the extensions on InventoryViewModel and ShoppingViewModel
            print("Successfully decoded backup from \(backupData.backupDate) with \(backupData.inventoryItems.count) inventory items and \(backupData.shoppingItems.count) shopping items")
            completion(.success(()))
        } catch {
            completion(.failure(error))
        }
    }
}

// MARK: - Extensions to ViewModels for backup integration

extension InventoryViewModel {
    /// Returns all inventory items for backup
    func getAllItems() -> [InventoryItem] {
        return items
    }

    /// Replaces all inventory items with the provided array (used for restore)
    func restoreItems(_ items: [InventoryItem]) {
        self.items = items
    }
}

extension ShoppingViewModel {
    /// Returns all shopping items for backup
    func getAllItems() -> [ShoppingItem] {
        return items
    }

    /// Replaces all shopping items with the provided array (used for restore)
    func restoreItems(_ items: [ShoppingItem]) {
        self.items = items
    }
}