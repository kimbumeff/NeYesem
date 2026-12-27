import Foundation
import Testing
import NeYesemCore

@Suite("KitchenIsolationTests")
struct KitchenIsolationTests {
    private func temporaryRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    @Test func oldRecordsStayUntouchedAndAbsentFromGuestAndAccount() throws {
        let base = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: base) }
        let guest = KitchenScope.guest(root: base)
        let owner = KitchenScope(uid: "guest", root: base)
        try guest.prepare()
        try owner.prepare()
        #expect(!KitchenScope.hasUnassignedFiles(root: base))
        let legacy = base.appendingPathComponent("kitchen.json")
        let original = Data("unassigned".utf8)
        try original.write(to: legacy)
        #expect(KitchenScope.hasUnassignedFiles(root: base))
        #expect(guest.directory != owner.directory)
        for scope in [guest, owner] {
            let file = FileKitchenPersistence(fileURL: scope.directory.appendingPathComponent("kitchen.json"))
            let loaded = try file.load()
            #expect(loaded == .empty)
            try file.save(.empty)
        }
        try owner.erase()
        let preserved = try Data(contentsOf: legacy)
        #expect(preserved == original)
        #expect(FileManager.default.fileExists(atPath: guest.directory.appendingPathComponent("kitchen.json").path))
    }

    @Test func separateOwnersSurviveReopenAndDeletion() throws {
        let base = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: base) }
        let uid = UUID().uuidString
        let a = KitchenScope(uid: uid, root: base)
        let b = KitchenScope(uid: UUID().uuidString, root: base)
        try a.prepare()
        try b.prepare()
        #expect(a.directory != b.directory)
        #expect(a.suite != b.suite)
        #expect(!a.directory.path.contains(uid))
        let fileA = a.directory.appendingPathComponent("kitchen.json")
        let fileB = b.directory.appendingPathComponent("kitchen.json")
        let saved = KitchenSnapshot(inventory: [], shopping: [], preferences: UserPreferences(allergies: [.susam]))
        try FileKitchenPersistence(fileURL: fileA).save(saved)
        let reopened = KitchenScope(uid: uid, root: base)
        let reloaded = try FileKitchenPersistence(fileURL: reopened.directory.appendingPathComponent("kitchen.json")).load()
        #expect(reloaded == saved)
        let empty = try FileKitchenPersistence(fileURL: fileB).load()
        #expect(empty == .empty)
        try FileKitchenPersistence(fileURL: fileB).save(.empty)
        try a.erase()
        try a.erase()
        #expect(!FileManager.default.fileExists(atPath: fileA.path))
        #expect(FileManager.default.fileExists(atPath: fileB.path))
    }

    @Test func corruptSnapshotCannotBeOverwrittenByAnEmptySave() throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("kitchen.json")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let broken = Data("{bad".utf8)
        try broken.write(to: file)
        let storage = FileKitchenPersistence(fileURL: file)
        let copy = storage
        #expect(throws: (any Error).self) { _ = try storage.load() }
        #expect(throws: (any Error).self) { try copy.save(.empty) }
        let after = try Data(contentsOf: file)
        #expect(after == broken)
        try copy.saveCookLog([])
    }

    @Test func brokenCookingLogDoesNotFreezePantry() throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("kitchen.json")
        let log = root.appendingPathComponent("cooklog.json")
        let storage = FileKitchenPersistence(fileURL: file)
        try storage.save(.empty)
        let broken = Data("[bad".utf8)
        try broken.write(to: log)
        #expect(throws: (any Error).self) { _ = try storage.loadCookLog() }
        #expect(throws: (any Error).self) { try storage.saveCookLog([]) }
        try storage.save(.empty)
        let after = try Data(contentsOf: log)
        #expect(after == broken)
    }

    @Test func failedClearCannotCommitNewOwnerOnRetry() {
        var owner = "personal"
        var attempts = 0
        func transition(_ target: String, move: Bool, canWrite: Bool) -> Bool {
            guard KitchenScope.prepareTransition(previous: owner, next: target, moving: move, discard: {
                attempts += 1
                return canWrite
            }) else { return false }
            owner = target
            return true
        }
        #expect(!transition("home", move: false, canWrite: false))
        #expect(owner == "personal")
        #expect(transition("home", move: false, canWrite: true))
        #expect(transition("home", move: false, canWrite: false))
        #expect(!transition("personal", move: false, canWrite: false))
        #expect(owner == "home")
        #expect(attempts == 3)
    }

    @Test func confirmationIsRequiredForEveryWriteAndSession() {
        var barrier = KitchenWriteBarrier()
        barrier.begin()
        barrier.begin()
        let old = barrier.generation
        let first = barrier.accepted(old)
        #expect(!first)
        barrier.invalidate()
        barrier.begin()
        let late = barrier.accepted(old)
        #expect(!late)
        #expect(barrier.outstanding == 1)
        let current = barrier.generation
        barrier.begin()
        let partial = barrier.accepted(current)
        let complete = barrier.accepted(current)
        #expect(!partial && complete)
        #expect(barrier.outstanding == 0)
    }
}
