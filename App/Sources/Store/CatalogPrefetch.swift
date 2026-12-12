import Foundation
import NeYesemCore

/// Decodes the bundled recipe catalog (≈1 MB JSON) on a background thread as early as possible,
/// so the work overlaps Firebase setup instead of blocking the first frame on its own.
/// `KitchenStore` takes the result; without `start()` it simply loads synchronously.
/// `recipes()` is safe to call from any thread and returns the same decoded result every time.
final class CatalogPrefetch: @unchecked Sendable {
    static let shared = CatalogPrefetch()

    private let lock = NSLock()
    private let done = DispatchGroup()
    private var isStarted = false
    private var result: Result<[Recipe], Error>?

    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard !isStarted else { return }
        isStarted = true
        done.enter()
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let loaded: Result<[Recipe], Error>
            do {
                loaded = .success(try RecipeCatalog.loadBundled())
            } catch {
                loaded = .failure(error)
            }
            lock.lock()
            result = loaded
            lock.unlock()
            done.leave()
        }
    }

    /// The prefetched catalog (waiting for it if needed), or a synchronous load.
    func recipes() throws -> [Recipe] {
        lock.lock()
        let started = isStarted
        lock.unlock()
        guard started else { return try RecipeCatalog.loadBundled() }
        done.wait()
        lock.lock()
        defer { lock.unlock() }
        return try result?.get() ?? RecipeCatalog.loadBundled()
    }
}
