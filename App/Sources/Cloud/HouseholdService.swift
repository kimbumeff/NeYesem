import FirebaseCore
import FirebaseFirestore
import Foundation
import NeYesemCore
import Observation
import os

enum HouseholdRole: String, Sendable {
    case owner
    case member
}

struct HouseholdMember: Equatable, Identifiable, Sendable {
    let uid: String
    let displayName: String?
    let role: HouseholdRole
    let joinedAt: Date?

    var id: String { uid }
}

struct HouseholdInfo: Equatable, Sendable {
    let id: String
    let name: String
    let ownerId: String
    let inviteCode: String
    /// Nil until the invite document has been read.
    let inviteExpiresAt: Date?
    /// Owner first, then by join date.
    let members: [HouseholdMember]
    let currentUID: String

    var isOwner: Bool { ownerId == currentUID }
    var hasOtherMembers: Bool { members.contains { $0.uid != currentUID } }
    var formattedInviteCode: String { InviteCode.formatted(inviteCode) }
    var shareMessage: String { InviteCode.shareMessage(for: inviteCode) }

    func isInviteExpired(now: Date = Date()) -> Bool {
        guard let inviteExpiresAt else { return false }
        return InviteCode.isExpired(expiresAt: inviteExpiresAt, now: now)
    }
}

/// Household sharing ("Evim"). Layout and invariants are enforced by firebase/firestore.rules:
///   users/{uid}/settings/household   { householdId }  — which kitchen the app syncs at launch
///   households/{hid}                 { name, ownerId, inviteCode, createdAt }
///   households/{hid}/members/{uid}   { uid, displayName?, role, joinedAt, inviteCode }
///   invites/{code}                   { householdId, createdBy, createdAt, expiresAt }
/// Every multi-document change is one batched write (Spark plan: no Cloud Functions).
///
/// The personal kitchen at users/{uid} is never touched: leaving a household returns the user to it.
/// When Firebase is not configured (or in UI tests) the state stays `.unavailable` and every
/// action is a no-op.
@MainActor
@Observable
final class HouseholdService {
    enum State: Equatable {
        case unavailable
        /// Not started yet, or waiting for the server to say which kitchen is ours.
        case loading
        /// Signed in, not in a household: the personal kitchen is used.
        case none
        case member(HouseholdInfo)
        /// The household could not be read; `retry()` tries again. Carries a Turkish message.
        case failed(String)
    }

    private(set) var state: State
    private(set) var isWorking = false
    private(set) var uid: String?
    /// Human-readable problem to show in UI; never a raw error.
    var errorMessage: String?
    /// Informational message (e.g. the owner removed you).
    var notice: String?

    private let isAvailable: Bool
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.neyesem.app", category: "Household")
    @ObservationIgnored private var pointerListener: ListenerRegistration?
    @ObservationIgnored private var householdListeners: [ListenerRegistration] = []
    @ObservationIgnored private var listenedHouseholdID: String?
    @ObservationIgnored private var sessionGeneration = 0
    @ObservationIgnored private var householdGeneration = 0
    @ObservationIgnored private var householdRecord: HouseholdRecord?
    @ObservationIgnored private var memberRecords: [HouseholdMember]?
    @ObservationIgnored private var inviteExpiry: (code: String, date: Date)?
    /// The code whose expiry was last requested, so each code is read once.
    @ObservationIgnored private var requestedInviteCode: String?
    /// Households we just left or lost; a late cached pointer must not re-attach them.
    @ObservationIgnored private var lostHouseholdIDs: Set<String> = []
    @ObservationIgnored private var movePantryRequested = false
    /// The kitchen the device's local copy belongs to (persisted per user).
    @ObservationIgnored private var lastConnectedOwner: KitchenOwner?

    init(isAvailable: Bool, defaults: UserDefaults = .standard) {
        self.isAvailable = isAvailable
        self.defaults = defaults
        state = isAvailable ? .loading : .unavailable
    }

    /// Which kitchen the store should sync. Nil when signed out, unavailable, or not resolved yet —
    /// never guess, or the wrong kitchen would be merged into the right one.
    var kitchenOwner: KitchenOwner? {
        guard let uid else { return nil }
        switch state {
        case .none: return .user(uid: uid)
        case let .member(info): return .household(id: info.id)
        case .unavailable, .loading, .failed: return nil
        }
    }

    var household: HouseholdInfo? {
        if case let .member(info) = state { return info }
        return nil
    }

    // MARK: Lifecycle

    /// Call when a user signs in. Follows their household pointer live.
    func start(uid newUID: String) {
        guard isAvailable, newUID != uid else { return }
        stop()
        uid = newUID
        lastConnectedOwner = Self.loadLastOwner(uid: newUID, defaults: defaults)
        state = .loading
        let generation = sessionGeneration
        pointerListener = pointerRef(newUID).addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            let event = snapshot.map(PointerEvent.init)
            Task { @MainActor in self?.handlePointer(event, error: error, generation: generation) }
        }
    }

    /// Call on sign-out.
    func stop() {
        sessionGeneration += 1
        pointerListener?.remove()
        pointerListener = nil
        detachHousehold()
        uid = nil
        lostHouseholdIDs = []
        movePantryRequested = false
        lastConnectedOwner = nil
        state = isAvailable ? .loading : .unavailable
    }

    func retry() {
        guard let current = uid else { return }
        stop()
        start(uid: current)
    }

    /// Call when `kitchenOwner` becomes non-nil, before connecting the store to that kitchen.
    /// True when the device's local pantry/shopping/recipes belong to a different kitchen and must
    /// be discarded instead of merged (KitchenStore.connectCloud merges local data into the target).
    /// False when merging is right: same kitchen as last time, nothing known yet (first launch), or
    /// the user chose "Dolabımı da eve taşı" (which copies — the personal cloud copy stays intact).
    func shouldDiscardLocalKitchen(for next: KitchenOwner) -> Bool {
        let moving = movePantryRequested
        movePantryRequested = false
        let previous = lastConnectedOwner
        lastConnectedOwner = next
        if let uid { Self.saveLastOwner(next, uid: uid, defaults: defaults) }
        if moving, case .household = next { return false }
        guard let previous else { return false }
        return previous != next
    }

    // MARK: Actions

    /// Creates a household owned by the signed-in user. `movePantry` copies the personal pantry and
    /// shopping list into it when the store connects.
    func create(name: String, memberName: String? = nil, movePantry: Bool = true) async {
        guard isAvailable, let uid, state == .none else { return }
        await perform(fallback: String(appLocalized: "Ev kurulamadı. Lütfen tekrar dene.")) {
            try await self.requireOnline(uid: uid)
            let householdID = self.db.collection("households").document().documentID
            let code = InviteCode.generate()
            let batch = self.db.batch()
            let household: [String: Any] = [
                "name": Self.householdName(name),
                "ownerId": uid,
                "inviteCode": code,
                "createdAt": FieldValue.serverTimestamp()
            ]
            batch.setData(household, forDocument: self.householdRef(householdID))
            batch.setData(Self.memberData(uid: uid, name: memberName, role: .owner, code: code), forDocument: self.memberRef(householdID, uid))
            batch.setData(self.inviteData(householdID: householdID, uid: uid), forDocument: self.inviteRef(code))
            batch.setData(["householdId": householdID], forDocument: self.pointerRef(uid))
            try await self.commit(batch, movePantry: movePantry)
        }
    }

    /// Joins with a code typed or pasted by the user (any spacing/case, or the whole share message).
    func join(code rawCode: String, memberName: String? = nil, movePantry: Bool = false) async {
        guard isAvailable, let uid, state == .none else { return }
        guard let code = InviteCode.parse(rawCode) else {
            errorMessage = HouseholdError.invalidCode.message
            return
        }
        await perform(fallback: String(appLocalized: "Eve katılamadın. Lütfen tekrar dene.")) {
            let invite = try await self.inviteRef(code).getDocument(source: .server)
            guard invite.exists, let householdID = invite.get("householdId") as? String else {
                throw HouseholdError.inviteNotFound
            }
            if let expiresAt = (invite.get("expiresAt") as? Timestamp)?.dateValue(),
               InviteCode.isExpired(expiresAt: expiresAt, now: Date()) {
                throw HouseholdError.inviteExpired
            }
            let batch = self.db.batch()
            batch.setData(Self.memberData(uid: uid, name: memberName, role: .member, code: code), forDocument: self.memberRef(householdID, uid))
            batch.setData(["householdId": householdID], forDocument: self.pointerRef(uid))
            do {
                try await self.commit(batch, movePantry: movePantry)
            } catch where Self.isPermissionDenied(error) {
                // Rotated or expired between the read and the write.
                throw HouseholdError.inviteNoLongerValid
            }
        }
    }

    /// Members leave; a lone owner deletes the household. An owner with members is blocked.
    func leave() async {
        guard case let .member(info) = state else { return }
        if info.isOwner, info.hasOtherMembers {
            errorMessage = HouseholdError.ownerHasMembers.message
            return
        }
        await perform(fallback: String(appLocalized: "Evden çıkılamadı. Lütfen tekrar dene.")) {
            try await self.leaveCurrentHousehold()
        }
    }

    /// For account deletion: leaves (or deletes the lone owner's) household so no membership or
    /// orphaned household is left behind. Throws `HouseholdError.ownerHasMembers` (see `.message`).
    func prepareForAccountDeletion(uid expectedUID: String) async throws {
        guard isAvailable, !isWorking, uid == expectedUID else { throw HouseholdError.membershipUnconfirmed }
        isWorking = true
        defer { isWorking = false }

        // A loading, failed or stale listener is not proof that the user has no household.
        let pointer = try await pointerRef(expectedUID).getDocument(source: .server)
        guard uid == expectedUID, !pointer.metadata.hasPendingWrites else {
            throw HouseholdError.membershipUnconfirmed
        }
        switch state {
        case .none where !pointer.exists:
            return
        case .member(let info) where pointer.data()?["householdId"] as? String == info.id:
            try await leaveCurrentHousehold()
            let remaining = try await pointerRef(expectedUID).getDocument(source: .server)
            guard uid == expectedUID, !remaining.exists, !remaining.metadata.hasPendingWrites else {
                throw HouseholdError.membershipUnconfirmed
            }
        default:
            throw HouseholdError.membershipUnconfirmed
        }
    }

    /// Owner only: replaces the invite code; the old one stops working immediately.
    func rotateCode() async {
        guard let uid, case let .member(info) = state, info.isOwner else { return }
        await perform(fallback: String(appLocalized: "Yeni kod oluşturulamadı. Lütfen tekrar dene.")) {
            try await self.requireOnline(uid: uid)
            var newCode = InviteCode.generate()
            while newCode == info.inviteCode { newCode = InviteCode.generate() }
            let oldInvite = try await self.inviteRef(info.inviteCode).getDocument(source: .server)
            let batch = self.db.batch()
            batch.setData(self.inviteData(householdID: info.id, uid: uid), forDocument: self.inviteRef(newCode))
            batch.updateData(["inviteCode": newCode], forDocument: self.householdRef(info.id))
            if oldInvite.exists {
                batch.deleteDocument(self.inviteRef(info.inviteCode))
            }
            try await batch.commit()
        }
    }

    /// Owner only: removes another member. Their app notices and returns them to their own kitchen.
    func remove(memberUID: String) async {
        guard let uid, memberUID != uid, case let .member(info) = state, info.isOwner,
              info.members.contains(where: { $0.uid == memberUID }) else { return }
        await perform(fallback: String(appLocalized: "Üye çıkarılamadı. Lütfen tekrar dene.")) {
            try await self.requireOnline(uid: uid)
            try await self.memberRef(info.id, memberUID).delete()
        }
    }

    // MARK: Pointer and household listeners

    private func handlePointer(_ event: PointerEvent?, error: Error?, generation: Int) {
        guard generation == sessionGeneration else { return }
        if let error {
            logger.error("Household pointer failed: \(String(describing: error), privacy: .private)")
            if !isResolved {
                state = .failed(String(appLocalized: "Ev bilgilerin alınamadı. İnternet bağlantını kontrol edip tekrar dene."))
            }
            return
        }
        // Only server-confirmed states: a pending local write may still be rejected.
        guard let event, !event.hasPendingWrites else { return }
        if let householdID = event.householdID, !lostHouseholdIDs.contains(householdID) {
            if listenedHouseholdID != householdID {
                attachHousehold(householdID)
            }
        } else if event.householdID != nil || !event.isFromCache {
            // A missing pointer read from an empty cache proves nothing; wait for the server.
            detachHousehold()
            state = .none
        }
    }

    private func attachHousehold(_ householdID: String) {
        detachHousehold()
        listenedHouseholdID = householdID
        let generation = householdGeneration
        if household?.id != householdID {
            state = .loading
        }
        let ref = householdRef(householdID)
        householdListeners = [
            ref.addSnapshotListener { [weak self] snapshot, error in
                let record = snapshot.flatMap(HouseholdRecord.init)
                let isMissing = snapshot.map { !$0.exists && !$0.metadata.isFromCache } ?? false
                Task { @MainActor in
                    self?.handleHousehold(record, isMissing: isMissing, error: error, householdID: householdID, generation: generation)
                }
            },
            ref.collection("members").addSnapshotListener { [weak self] snapshot, error in
                let members = snapshot.map { $0.documents.compactMap(HouseholdMember.init(document:)) }
                let isFromCache = snapshot?.metadata.isFromCache ?? true
                Task { @MainActor in
                    self?.handleMembers(members, isFromCache: isFromCache, error: error, householdID: householdID, generation: generation)
                }
            }
        ]
    }

    private func detachHousehold() {
        householdGeneration += 1
        householdListeners.forEach { $0.remove() }
        householdListeners = []
        listenedHouseholdID = nil
        householdRecord = nil
        memberRecords = nil
        inviteExpiry = nil
        requestedInviteCode = nil
    }

    private func handleHousehold(_ record: HouseholdRecord?, isMissing: Bool, error: Error?, householdID: String, generation: Int) {
        guard generation == householdGeneration else { return }
        if let error {
            listenerFailed(error, householdID: householdID)
            return
        }
        if isMissing {
            lostAccess(to: householdID)
            return
        }
        guard let record else { return }
        householdRecord = record
        if requestedInviteCode != record.inviteCode {
            requestedInviteCode = record.inviteCode
            loadInviteExpiry(code: record.inviteCode, generation: generation)
        }
        publish()
    }

    private func handleMembers(_ members: [HouseholdMember]?, isFromCache: Bool, error: Error?, householdID: String, generation: Int) {
        guard generation == householdGeneration else { return }
        if let error {
            listenerFailed(error, householdID: householdID)
            return
        }
        guard let members, let uid else { return }
        if !isFromCache, !members.contains(where: { $0.uid == uid }) {
            lostAccess(to: householdID)
            return
        }
        memberRecords = members.sorted(by: Self.memberOrder)
        publish()
    }

    private func listenerFailed(_ error: Error, householdID: String) {
        logger.error("Household listener failed: \(String(describing: error), privacy: .private)")
        if Self.isPermissionDenied(error) {
            // Reading requires membership: we were removed, or the household was deleted.
            lostAccess(to: householdID)
        } else if !isResolved {
            state = .failed(String(appLocalized: "Ev bilgilerin alınamadı. İnternet bağlantını kontrol edip tekrar dene."))
        }
    }

    /// Back to the personal kitchen; clears our stale pointer so the next launch agrees.
    private func lostAccess(to householdID: String) {
        detachHousehold()
        lostHouseholdIDs.insert(householdID)
        state = .none
        notice = String(appLocalized: "Artık bu evin üyesi değilsin. Kendi dolabına döndün; kişisel dolabın olduğu gibi duruyor.")
        guard let uid else { return }
        let pointer = pointerRef(uid)
        Task { [logger = self.logger] in
            do {
                let snapshot = try await pointer.getDocument(source: .server)
                if snapshot.get("householdId") as? String == householdID {
                    try await pointer.delete()
                }
            } catch {
                logger.error("Stale pointer cleanup failed: \(String(describing: error), privacy: .private)")
            }
        }
    }

    private func loadInviteExpiry(code: String, generation: Int) {
        let ref = inviteRef(code)
        Task { [weak self, logger = self.logger] in
            do {
                let snapshot = try await ref.getDocument()
                guard let date = (snapshot.get("expiresAt") as? Timestamp)?.dateValue() else { return }
                guard let self, generation == self.householdGeneration else { return }
                self.inviteExpiry = (code, date)
                self.publish()
            } catch {
                logger.error("Invite read failed: \(String(describing: error), privacy: .private)")
            }
        }
    }

    private func publish() {
        guard let uid, let householdID = listenedHouseholdID, let record = householdRecord, let members = memberRecords else { return }
        let expiry = inviteExpiry?.code == record.inviteCode ? inviteExpiry?.date : nil
        state = .member(HouseholdInfo(
            id: householdID,
            name: record.name,
            ownerId: record.ownerId,
            inviteCode: record.inviteCode,
            inviteExpiresAt: expiry,
            members: members,
            currentUID: uid
        ))
    }

    private var isResolved: Bool {
        switch state {
        case .none, .member: return true
        case .unavailable, .loading, .failed: return false
        }
    }

    // MARK: Leaving

    private func leaveCurrentHousehold() async throws {
        guard let uid, case let .member(info) = state else { return }
        try await requireOnline(uid: uid)
        if info.isOwner {
            try await deleteHousehold(info, uid: uid)
        } else {
            detachHousehold()
            do {
                let batch = db.batch()
                batch.deleteDocument(memberRef(info.id, uid))
                batch.deleteDocument(pointerRef(uid))
                try await batch.commit()
            } catch {
                attachHousehold(info.id)
                throw error
            }
        }
        lostHouseholdIDs.insert(info.id)
        state = .none
    }

    /// Lone owner only: deletes the shared kitchen in batches, then invite, membership, household
    /// and pointer together.
    private func deleteHousehold(_ info: HouseholdInfo, uid: String) async throws {
        let members = try await membersRef(info.id).getDocuments(source: .server)
        guard members.documents.allSatisfy({ $0.documentID == uid }) else { throw HouseholdError.ownerHasMembers }
        let invite = try await inviteRef(info.inviteCode).getDocument(source: .server)
        detachHousehold()
        do {
            for name in ["inventory", "shopping", "recipes"] {
                let documents = try await householdRef(info.id).collection(name).getDocuments(source: .server).documents
                for chunk in documents.chunked(into: Self.batchLimit) {
                    let batch = db.batch()
                    chunk.forEach { batch.deleteDocument($0.reference) }
                    try await batch.commit()
                }
            }
            let batch = db.batch()
            if invite.exists {
                batch.deleteDocument(inviteRef(info.inviteCode))
            }
            batch.deleteDocument(memberRef(info.id, uid))
            batch.deleteDocument(householdRef(info.id))
            batch.deleteDocument(pointerRef(uid))
            try await batch.commit()
        } catch {
            attachHousehold(info.id)
            throw error
        }
    }

    // MARK: Helpers

    private static let batchLimit = 450

    private var db: Firestore { Firestore.firestore() }

    private func pointerRef(_ uid: String) -> DocumentReference {
        db.collection("users").document(uid).collection("settings").document("household")
    }

    private func householdRef(_ id: String) -> DocumentReference {
        db.collection("households").document(id)
    }

    private func membersRef(_ householdID: String) -> CollectionReference {
        householdRef(householdID).collection("members")
    }

    private func memberRef(_ householdID: String, _ uid: String) -> DocumentReference {
        membersRef(householdID).document(uid)
    }

    private func inviteRef(_ code: String) -> DocumentReference {
        db.collection("invites").document(code)
    }

    private func inviteData(householdID: String, uid: String) -> [String: Any] {
        [
            "householdId": householdID,
            "createdBy": uid,
            "createdAt": FieldValue.serverTimestamp(),
            "expiresAt": Timestamp(date: InviteCode.expiry(from: Date()))
        ]
    }

    private static func memberData(uid: String, name: String?, role: HouseholdRole, code: String) -> [String: Any] {
        var data: [String: Any] = [
            "uid": uid,
            "role": role.rawValue,
            "joinedAt": FieldValue.serverTimestamp(),
            "inviteCode": code
        ]
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            data["displayName"] = String(trimmed.prefix(60))
        }
        return data
    }

    private static func householdName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return String((trimmed.isEmpty ? "Evimiz" : trimmed).prefix(60))
    }

    /// Fails fast offline: batched writes would otherwise wait for a connection indefinitely.
    private func requireOnline(uid: String) async throws {
        _ = try await pointerRef(uid).getDocument(source: .server)
    }

    /// Waits for the server to accept the batch. The pointer listener then attaches the household.
    private func commit(_ batch: WriteBatch, movePantry: Bool) async throws {
        movePantryRequested = movePantry
        do {
            try await batch.commit()
        } catch {
            movePantryRequested = false
            throw error
        }
        if state == .none {
            state = .loading
        }
    }

    private func perform(fallback: String, _ work: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await work()
        } catch {
            logger.error("Household action failed: \(String(describing: error), privacy: .private)")
            errorMessage = Self.message(for: error, fallback: fallback)
        }
    }

    private static func message(for error: Error, fallback: String) -> String {
        if let householdError = error as? HouseholdError { return householdError.message }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain, nsError.code == FirestoreErrorCode.Code.unavailable.rawValue {
            return String(appLocalized: "İnternet bağlantısı yok gibi görünüyor. Bağlanınca tekrar dene.")
        }
        return fallback
    }

    private static func isPermissionDenied(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == FirestoreErrorDomain && nsError.code == FirestoreErrorCode.Code.permissionDenied.rawValue
    }

    private static func memberOrder(_ lhs: HouseholdMember, _ rhs: HouseholdMember) -> Bool {
        if lhs.role != rhs.role { return lhs.role == .owner }
        switch (lhs.joinedAt, rhs.joinedAt) {
        case let (left?, right?) where left != right: return left < right
        case (.some, nil): return true
        case (nil, .some): return false
        default: return lhs.uid < rhs.uid
        }
    }

    // MARK: Last connected kitchen (per user, on this device)

    private static func ownerKey(_ uid: String) -> String { "household.lastKitchen.\(uid)" }

    private static func loadLastOwner(uid: String, defaults: UserDefaults) -> KitchenOwner? {
        guard let value = defaults.string(forKey: ownerKey(uid)) else { return nil }
        if value == "user" { return .user(uid: uid) }
        let prefix = "household:"
        guard value.hasPrefix(prefix) else { return nil }
        return .household(id: String(value.dropFirst(prefix.count)))
    }

    private static func saveLastOwner(_ owner: KitchenOwner, uid: String, defaults: UserDefaults) {
        let value: String
        switch owner {
        case .user: value = "user"
        case let .household(id): value = "household:\(id)"
        }
        defaults.set(value, forKey: ownerKey(uid))
    }
}

enum HouseholdError: Error, Equatable {
    case invalidCode
    case inviteNotFound
    case inviteExpired
    case inviteNoLongerValid
    case ownerHasMembers
    case membershipUnconfirmed

    var message: String {
        switch self {
        case .invalidCode: return String(appLocalized: "Kod 8 karakter olmalı, örneğin ABCD-EFGH.")
        case .inviteNotFound: return String(appLocalized: "Bu kodla bir ev bulamadık. Kodu kontrol edip tekrar dene.")
        case .inviteExpired: return String(appLocalized: "Bu kodun süresi dolmuş. Ev sahibinden yeni bir kod iste.")
        case .inviteNoLongerValid: return String(appLocalized: "Bu kod artık geçerli değil. Ev sahibinden yeni bir kod iste.")
        case .membershipUnconfirmed:
            return String(appLocalized: "Ev üyeliğin doğrulanamadı. Bağlantını kontrol edip tekrar dene.")
        case .ownerHasMembers: return String(appLocalized: "Önce diğer üyeleri çıkar. Ev sahibi, evde başka üye varken ayrılamaz.")
        }
    }
}

// MARK: - Decoding (runs on Firestore's callback thread)

private struct PointerEvent: Sendable {
    let householdID: String?
    let isFromCache: Bool
    let hasPendingWrites: Bool

    init(_ snapshot: DocumentSnapshot) {
        householdID = snapshot.data()?["householdId"] as? String
        isFromCache = snapshot.metadata.isFromCache
        hasPendingWrites = snapshot.metadata.hasPendingWrites
    }
}

private struct HouseholdRecord: Equatable, Sendable {
    let name: String
    let ownerId: String
    let inviteCode: String

    init?(_ snapshot: DocumentSnapshot) {
        guard let data = snapshot.data(),
              let ownerId = data["ownerId"] as? String,
              let inviteCode = data["inviteCode"] as? String else { return nil }
        self.name = (data["name"] as? String) ?? "Evimiz"
        self.ownerId = ownerId
        self.inviteCode = inviteCode
    }
}

private extension HouseholdMember {
    init?(document: QueryDocumentSnapshot) {
        let data = document.data()
        guard let roleValue = data["role"] as? String, let role = HouseholdRole(rawValue: roleValue) else { return nil }
        self.init(
            uid: document.documentID,
            displayName: data["displayName"] as? String,
            role: role,
            joinedAt: (data["joinedAt"] as? Timestamp)?.dateValue()
        )
    }
}
