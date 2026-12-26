import CryptoKit
import Foundation

/// A previously signed-in account must never become the source of a guest/cloud merge.
/// No owner is inferred for older device-local files. The guest store stays on the device.
struct KitchenScope {
    let directory: URL
    let suite: String

    init(uid: String, root: URL = FileKitchenPersistence.defaultURL.deletingLastPathComponent()) {
        let token = SHA256.hash(data: Data(uid.utf8)).map { String(format: "%02x", $0) }.joined()
        directory = root.appendingPathComponent("AccountKitchens", isDirectory: true)
            .appendingPathComponent(token, isDirectory: true)
        suite = "com.neyesem.kitchen." + token
    }

    private init(directory: URL, suite: String) {
        self.directory = directory
        self.suite = suite
    }

    // The pre-isolation root can contain records from several people. Preserve it
    // in place, never use it as an implicit guest store or infer ownership from login.
    static func guest(root: URL = FileKitchenPersistence.defaultURL.deletingLastPathComponent()) -> KitchenScope {
        KitchenScope(directory: root.appendingPathComponent("GuestKitchen-v2", isDirectory: true),
                     suite: "com.neyesem.guest.v2")
    }

    static func hasUnassignedFiles(root: URL = FileKitchenPersistence.defaultURL.deletingLastPathComponent()) -> Bool {
        ["kitchen.json", "cooklog.json", "recipe-library.json", "RecipePhotos", "meal-plan.json"].contains {
            FileManager.default.fileExists(atPath: root.appendingPathComponent($0).path)
        }
    }

    func prepare() throws {
        var folder = directory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }

    func erase() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }
}
