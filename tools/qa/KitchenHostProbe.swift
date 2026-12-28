#if DEBUG && targetEnvironment(simulator)
import Foundation
import NeYesemCore

@MainActor
enum KitchenHostProbe {
    private enum Fault: Error { case offline, corrupt, failed(Int) }
    private static func check(_ condition: Bool, line: Int = #line) throws {
        if !condition { throw Fault.failed(line) }
    }

    @MainActor private final class Cloud: KitchenCloudSync {
        var remote: KitchenSnapshot = .empty
        var offline = false
        var pushes: [KitchenChanges] = []
        var update: (@MainActor (CloudUpdate) -> Void)?
        var duringFetch: (@MainActor () -> Void)?
        func fetch() async throws -> KitchenSnapshot {
            duringFetch?()
            if offline { throw Fault.offline }
            return remote
        }
        func push(_ changes: KitchenChanges, completion: @escaping @MainActor (Error?) -> Void) throws {
            pushes.append(changes)
            completion(offline ? Fault.offline : nil)
        }
        func startListening(onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
                            onError: @escaping @MainActor (Error) -> Void) { update = onUpdate }
        func stopListening() {} // Keep queued callback to exercise generation checks.
        func deleteAll() async throws { throw Fault.failed(#line) }
    }

    private static let legacy = Data("""
    {"shopping":[{"id":"BCAF6143-DB85-4332-A44C-078F153F518A","normalizedName":"elma","displayName":"Elma","createdAt":"2025-01-01T00:00:00Z"}],"preferences":{"allergies":["gluten"],"defaultServings":3}}
    """.utf8)

    static func upgrade() async throws {
        let a = UUID().uuidString, b = UUID().uuidString
        let first = KitchenScope(uid: a), second = KitchenScope(uid: b)
        let unowned = FileKitchenPersistence.defaultURL
        let guestFile = KitchenScope.guest().directory.appendingPathComponent("kitchen.json")
        try check(!FileManager.default.fileExists(atPath: guestFile.path))
        try first.prepare()
        try legacy.write(to: unowned, options: .withoutOverwriting)
        defer {
            try? FileManager.default.removeItem(at: unowned)
            try? first.erase()
            try? second.erase()
        }
        try legacy.write(to: first.directory.appendingPathComponent("kitchen.json"), options: .withoutOverwriting)
        let session = KitchenSession(uid: a)
        let old = session.store
        try check(session.ready && old.shopping.count == 1 && old.preferences.allergies == [.gluten])
        try check(old.shopping[0].createdAt == old.shopping[0].updatedAt && old.preferences.defaultServings == 3)
        old.setDefaultServings(4)
        let cloud = Cloud()
        await old.connectCloud(cloud, key: "user:" + a)
        try check(old.syncStatus == .on && cloud.update != nil)
        let saved = old.snapshot
        session.select(b)
        try check(session.ready && session.store.snapshot.isEmpty)
        session.store.addShopping(text: "Muz")
        let bIDs = session.store.shopping.map(\.id)
        try check(bIDs.count == 1)
        cloud.update?(.shopping([]))
        try check(old.snapshot == saved && session.store.shopping.map(\.id) == bIDs)
        session.select(nil)
        try check(session.ready && session.store.snapshot.isEmpty)
        session.store.addShopping(text: "Çilek")
        let guestIDs = session.store.shopping.map(\.id)
        try check(guestIDs.count == 1 && guestIDs != bIDs)
        session.select(a)
        try check(session.store.snapshot == saved && session.store.preferences.defaultServings == 4)
        session.select(b)
        try first.erase()
        session.select(a)
        try check(session.ready && session.store.snapshot.isEmpty)
        let restored = Cloud()
        restored.remote = saved
        await session.store.connectCloud(restored, key: "user:" + a)
        try check(session.store.snapshot == saved)
        session.select(b)
        try check(session.store.shopping.map(\.id) == bIDs)
        session.select(nil)
        try check(session.store.shopping.map(\.id) == guestIDs)
        session.select(a)
        try check(session.store.snapshot == saved)
        try check(try Data(contentsOf: unowned) == legacy)
        try FileManager.default.removeItem(at: guestFile)
    }

    static func reconnect() async throws {
        let a = UUID().uuidString, key = "user:" + a
        defer { try? KitchenScope(uid: a).erase() }
        let session = KitchenSession(uid: a)
        let cloud = Cloud()
        cloud.offline = true
        await session.store.connectCloud(cloud, key: key)
        try check(session.store.syncStatus == .failed && cloud.pushes.isEmpty)
        session.store.addShopping(text: "Armut")
        let ids = session.store.shopping.map(\.id)
        try check(ids.count == 1)
        session.select(nil)
        session.select(a)
        cloud.offline = false
        await session.store.connectCloud(cloud, key: key)
        try check(session.store.syncStatus == .on && cloud.pushes.count == 1)
        try check(cloud.pushes[0].shopping.upserts.map(\.id) == ids)
        let delayed = Cloud()
        let store = session.store
        delayed.duringFetch = { session.select(nil) }
        await store.connectCloud(delayed, key: key)
        try check(store.syncStatus == .off && delayed.pushes.isEmpty && delayed.update == nil)
        try check(session.uid == nil && session.store.shopping.map(\.id) != ids)
        session.select(a)
        try check(session.store.shopping.map(\.id) == ids)
    }

    static func badData() throws {
        let scope = KitchenScope(uid: UUID().uuidString)
        try scope.prepare()
        defer { try? scope.erase() }
        let url = scope.directory.appendingPathComponent("kitchen.json")
        try legacy.write(to: url)
        let disk = FileKitchenPersistence(fileURL: url)
        let saved = try disk.load()
        try check(saved.shopping.count == 1)
        let item = saved.shopping[0]
        let key = item.id.uuidString
        let valid = try FirestoreKitchenSync.checkedRecords([key]) { ($0, item) }
        try check(valid == saved.shopping)
        for keys in [[key, "broken"], [UUID().uuidString], [key, key]] {
            let result = Result {
                try FirestoreKitchenSync.checkedRecords(keys) { id -> (String, ShoppingItem) in
                    if id == "broken" { throw Fault.corrupt }
                    return (id, item)
                }
            }
            if case .success = result { throw Fault.failed(#line) }
        }
        let invalid = Data(#"{"deletions":"corrupt"}"#.utf8)
        try invalid.write(to: url)
        try check((try? disk.load()) == nil)
        try check((try? disk.save(saved)) == nil)
        try check(try Data(contentsOf: url) == invalid)
    }

    private struct FailingDisk: KitchenPersistence {
        let disk: FileKitchenPersistence
        let marker: URL
        func load() throws -> KitchenSnapshot { try disk.load() }
        func save(_ snapshot: KitchenSnapshot) throws {
            if FileManager.default.fileExists(atPath: marker.path) { throw CocoaError(.fileWriteNoPermission) }
            try disk.save(snapshot)
        }
    }

    static func writeFailure() async throws {
        let id = UUID().uuidString
        let scope = KitchenScope(uid: id)
        try scope.prepare()
        defer { try? scope.erase() }
        let file = scope.directory.appendingPathComponent("kitchen.json")
        try legacy.write(to: file)
        let disk = FailingDisk(disk: FileKitchenPersistence(fileURL: file),
                               marker: scope.directory.appendingPathComponent("locked"))
        let store = KitchenStore(persistence: disk, defaults: UserDefaults(suiteName: scope.suite)!)
        let cloud = Cloud()
        await store.connectCloud(cloud, key: "user:" + id)
        try check(store.syncStatus == .on && cloud.update != nil)
        let saved = store.snapshot
        try Data().write(to: disk.marker)
        cloud.update?(.preferences(.empty))
        try check(store.syncStatus == .failed && store.snapshot == saved)
        try check(try disk.load() == saved)
        try FileManager.default.removeItem(at: disk.marker)
        cloud.remote = saved
        await store.connectCloud(cloud, key: "user:" + id)
        cloud.update?(.shopping([]))
        try check(store.syncStatus == .on && store.shopping.isEmpty && store.preferences.allergies == [.gluten])
        try check(try disk.load() == store.snapshot)
    }
}
#endif
