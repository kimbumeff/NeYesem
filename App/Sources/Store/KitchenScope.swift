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
