import Foundation
import FirebaseFirestore
import FirebaseAuth

// MARK: - Household Models

struct Household: Identifiable, Equatable, Codable {
    let id: UUID
    var name: String
    let inviteCode: String
    let ownerId: String
    var memberIds: [String]
    let createdAt: Date
    var updatedAt: Date
    let documentID: String?

    init(id: UUID = UUID(), name: String, inviteCode: String, ownerId: String, memberIds: [String] = [], createdAt: Date = Date(), updatedAt: Date = Date(), documentID: String? = nil) {
        self.id = id
        self.name = name
        self.inviteCode = inviteCode
        self.ownerId = ownerId
        self.memberIds = memberIds
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.documentID = documentID
    }

    var isOwner: Bool {
        return ownerId == Auth.auth().currentUser?.uid
    }
}

struct HouseholdMember: Identifiable, Equatable, Codable {
    let id: UUID
    let householdId: String
    let userId: String
    let userEmail: String
    let role: MemberRole
    let joinedAt: Date
    let documentID: String?

    init(id: UUID = UUID(), householdId: String, userId: String, userEmail: String, role: MemberRole = .member, joinedAt: Date = Date(), documentID: String? = nil) {
        self.id = id
        self.householdId = householdId
        self.userId = userId
        self.userEmail = userEmail
        self.role = role
        self.joinedAt = joinedAt
        self.documentID = documentID
    }
}

enum MemberRole: String, CaseIterable, Codable {
    case owner = "owner"
    case admin = "admin"
    case member = "member"
}

// MARK: - HouseholdService Protocol

protocol HouseholdServiceProtocol {
    func createHousehold(name: String, completion: @escaping (Result<Household, Error>) -> Void)
    func joinHousehold(inviteCode: String, completion: @escaping (Result<Household, Error>) -> Void)
    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void)
    func fetchUserHouseholds(userId: String, completion: @escaping (Result<[Household], Error>) -> Void)
    func updateHousehold(_ household: Household, completion: @escaping (Result<Void, Error>) -> Void)
    func deleteHousehold(householdId: String, completion: @escaping (Result<Void, Error>) -> Void)
    func inviteMember(householdId: String, email: String, role: MemberRole, completion: @escaping (Result<HouseholdMember, Error>) -> Void)
    func removeMember(householdId: String, memberId: String, completion: @escaping (Result<Void, Error>) -> Void)
    func updateMemberRole(householdId: String, memberId: String, role: MemberRole, completion: @escaping (Result<Void, Error>) -> Void)
    func listenToHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) -> ListenerRegistration
    func listenToHouseholdMembers(householdId: String, completion: @escaping (Result<[HouseholdMember], Error>) -> Void) -> ListenerRegistration
    func generateInviteCode() -> String
}

// MARK: - HouseholdService Implementation

final class HouseholdService: HouseholdServiceProtocol {
    private let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    // MARK: - Household CRUD

    func createHousehold(name: String, completion: @escaping (Result<Household, Error>) -> Void) {
        guard let currentUser = Auth.auth().currentUser else {
            completion(.failure(NSError(domain: "HouseholdService", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])))
            return
        }

        let inviteCode = generateInviteCode()
        let householdId = UUID().uuidString
        let now = Date()

        let household = Household(
            id: UUID(uuidString: householdId) ?? UUID(),
            name: name,
            inviteCode: inviteCode,
            ownerId: currentUser.uid,
            memberIds: [currentUser.uid],
            createdAt: now,
            updatedAt: now,
            documentID: householdId
        )

        let householdData: [String: Any] = [
            "id": household.id.uuidString,
            "name": household.name,
            "inviteCode": household.inviteCode,
            "ownerId": household.ownerId,
            "memberIds": household.memberIds,
            "createdAt": Timestamp(date: household.createdAt),
            "updatedAt": Timestamp(date: household.updatedAt)
        ]

        // Create household document
        db.collection("households").document(householdId).setData(householdData) { [weak self] error in
            if let error = error {
                completion(.failure(error))
                return
            }

            // Add owner as a member
            self?.addOwnerAsMember(householdId: householdId, userId: currentUser.uid, email: currentUser.email ?? "") { memberResult in
                switch memberResult {
                case .success:
                    completion(.success(household))
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        }
    }

    private func addOwnerAsMember(householdId: String, userId: String, email: String, completion: @escaping (Result<HouseholdMember, Error>) -> Void) {
        let memberId = UUID().uuidString
        let now = Date()

        let member = HouseholdMember(
            id: UUID(uuidString: memberId) ?? UUID(),
            householdId: householdId,
            userId: userId,
            userEmail: email,
            role: .owner,
            joinedAt: now,
            documentID: memberId
        )

        let memberData: [String: Any] = [
            "id": member.id.uuidString,
            "householdId": member.householdId,
            "userId": member.userId,
            "userEmail": member.userEmail,
            "role": member.role.rawValue,
            "joinedAt": Timestamp(date: member.joinedAt)
        ]

        db.collection("households").document(householdId).collection("members").document(memberId).setData(memberData) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(member))
            }
        }
    }

    func joinHousehold(inviteCode: String, completion: @escaping (Result<Household, Error>) -> Void) {
        guard let currentUser = Auth.auth().currentUser else {
            completion(.failure(NSError(domain: "HouseholdService", code: -1, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])))
            return
        }

        // Find household by invite code
        db.collection("households")
            .whereField("inviteCode", isEqualTo: inviteCode.uppercased())
            .limit(to: 1)
            .getDocuments { [weak self] snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                guard let document = snapshot?.documents.first else {
                    completion(.failure(NSError(domain: "HouseholdService", code: -2, userInfo: [NSLocalizedDescriptionKey: "Geçersiz davet kodu"])))
                    return
                }

                let data = document.data()
                let householdId = document.documentID

                // Check if already a member
                let memberIds = data["memberIds"] as? [String] ?? []
                if memberIds.contains(currentUser.uid) {
                    let household = self?.parseHousehold(document: document)
                    if let household = household {
                        completion(.success(household))
                    } else {
                        completion(.failure(NSError(domain: "HouseholdService", code: -3, userInfo: [NSLocalizedDescriptionKey: "Hane verisi okunamadı"])))
                    }
                    return
                }

                // Add user as member
                self?.addMemberToHousehold(householdId: householdId, userId: currentUser.uid, email: currentUser.email ?? "", role: .member) { result in
                    switch result {
                    case .success:
                        // Update household memberIds array
                        let updatedMemberIds = memberIds + [currentUser.uid]
                        self?.db.collection("households").document(householdId).updateData([
                            "memberIds": updatedMemberIds,
                            "updatedAt": Timestamp(date: Date())
                        ]) { error in
                            if let error = error {
                                completion(.failure(error))
                            } else {
                                // Return updated household
                                var household = self?.parseHousehold(document: document) ?? Household(
                                    id: UUID(uuidString: householdId) ?? UUID(),
                                    name: data["name"] as? String ?? "",
                                    inviteCode: data["inviteCode"] as? String ?? "",
                                    ownerId: data["ownerId"] as? String ?? "",
                                    memberIds: updatedMemberIds,
                                    createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
                                    updatedAt: Date(),
                                    documentID: householdId
                                )
                                household.memberIds = updatedMemberIds
                                household.updatedAt = Date()
                                completion(.success(household))
                            }
                        }
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            }
    }

    private func addMemberToHousehold(householdId: String, userId: String, email: String, role: MemberRole, completion: @escaping (Result<Void, Error>) -> Void) {
        let memberId = UUID().uuidString
        let now = Date()

        let memberData: [String: Any] = [
            "id": memberId,
            "householdId": householdId,
            "userId": userId,
            "userEmail": email,
            "role": role.rawValue,
            "joinedAt": Timestamp(date: now)
        ]

        db.collection("households").document(householdId).collection("members").document(memberId).setData(memberData) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) {
        db.collection("households").document(householdId).getDocument { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let document = snapshot, document.exists else {
                completion(.failure(NSError(domain: "HouseholdService", code: -4, userInfo: [NSLocalizedDescriptionKey: "Hane bulunamadı"])))
                return
            }

            if let household = self.parseHousehold(document: document) {
                completion(.success(household))
            } else {
                completion(.failure(NSError(domain: "HouseholdService", code: -5, userInfo: [NSLocalizedDescriptionKey: "Hane verisi okunamadı"])))
            }
        }
    }

    func fetchUserHouseholds(userId: String, completion: @escaping (Result<[Household], Error>) -> Void) {
        db.collection("households")
            .whereField("memberIds", arrayContains: userId)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                guard let documents = snapshot?.documents else {
                    completion(.success([]))
                    return
                }

                let households = documents.compactMap { self.parseHousehold(document: $0) }
                completion(.success(households))
            }
    }

    func updateHousehold(_ household: Household, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let documentID = household.documentID else {
            completion(.failure(NSError(domain: "HouseholdService", code: -6, userInfo: [NSLocalizedDescriptionKey: "No document ID for household"])))
            return
        }

        var data: [String: Any] = [
            "name": household.name,
            "memberIds": household.memberIds,
            "updatedAt": Timestamp(date: Date())
        ]

        db.collection("households").document(documentID).updateData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func deleteHousehold(householdId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        // Delete household members subcollection first
        let membersRef = db.collection("households").document(householdId).collection("members")
        membersRef.getDocuments { [weak self] snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            let batch = self?.db.batch()
            snapshot?.documents.forEach { doc in
                batch?.deleteDocument(doc.reference)
            }

            batch?.commit { error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                // Delete household document
                self?.db.collection("households").document(householdId).delete { error in
                    if let error = error {
                        completion(.failure(error))
                    } else {
                        completion(.success(()))
                    }
                }
            }
        }
    }

    // MARK: - Member Management

    func inviteMember(householdId: String, email: String, role: MemberRole, completion: @escaping (Result<HouseholdMember, Error>) -> Void) {
        // Check if user exists (by email)
        // For now, we'll add them as a pending member
        // In a production app, you'd look up the user by email first

        let memberId = UUID().uuidString
        let now = Date()

        let member = HouseholdMember(
            id: UUID(uuidString: memberId) ?? UUID(),
            householdId: householdId,
            userId: "", // Will be filled when user accepts
            userEmail: email,
            role: role,
            joinedAt: now,
            documentID: memberId
        )

        let memberData: [String: Any] = [
            "id": member.id.uuidString,
            "householdId": member.householdId,
            "userId": member.userId,
            "userEmail": member.userEmail,
            "role": member.role.rawValue,
            "joinedAt": Timestamp(date: member.joinedAt),
            "pending": true
        ]

        db.collection("households").document(householdId).collection("members").document(memberId).setData(memberData) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(member))
            }
        }
    }

    func removeMember(householdId: String, memberId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        // Get member to find userId
        db.collection("households").document(householdId).collection("members").document(memberId).getDocument { [weak self] snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let document = snapshot, document.exists,
                  let data = document.data(),
                  let userId = data["userId"] as? String else {
                completion(.failure(NSError(domain: "HouseholdService", code: -7, userInfo: [NSLocalizedDescriptionKey: "Üye bulunamadı"])))
                return
            }

            // Remove from members collection
            self?.db.collection("households").document(householdId).collection("members").document(memberId).delete { error in
                if let error = error {
                    completion(.failure(error))
                    return
                }

                // Remove from household memberIds array
                self?.db.collection("households").document(householdId).getDocument { snapshot, error in
                    if let error = error {
                        completion(.failure(error))
                        return
                    }

                    guard let document = snapshot, document.exists,
                          var memberIds = document.data()?["memberIds"] as? [String] else {
                        completion(.success(()))
                        return
                    }

                    memberIds.removeAll { $0 == userId }

                    self?.db.collection("households").document(householdId).updateData([
                        "memberIds": memberIds,
                        "updatedAt": Timestamp(date: Date())
                    ]) { error in
                        if let error = error {
                            completion(.failure(error))
                        } else {
                            completion(.success(()))
                        }
                    }
                }
            }
        }
    }

    func updateMemberRole(householdId: String, memberId: String, role: MemberRole, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("households").document(householdId).collection("members").document(memberId).updateData([
            "role": role.rawValue
        ]) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    // MARK: - Real-time Listeners

    func listenToHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) -> ListenerRegistration {
        return db.collection("households").document(householdId).addSnapshotListener { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let document = snapshot, document.exists else {
                completion(.failure(NSError(domain: "HouseholdService", code: -8, userInfo: [NSLocalizedDescriptionKey: "Hane bulunamadı"])))
                return
            }

            if let household = self.parseHousehold(document: document) {
                completion(.success(household))
            } else {
                completion(.failure(NSError(domain: "HouseholdService", code: -9, userInfo: [NSLocalizedDescriptionKey: "Hane verisi okunamadı"])))
            }
        }
    }

    func listenToHouseholdMembers(householdId: String, completion: @escaping (Result<[HouseholdMember], Error>) -> Void) -> ListenerRegistration {
        return db.collection("households").document(householdId).collection("members").addSnapshotListener { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let documents = snapshot?.documents else {
                completion(.success([]))
                return
            }

            let members = documents.compactMap { self.parseMember(document: $0) }
            completion(.success(members))
        }
    }

    // MARK: - Helpers

    func generateInviteCode() -> String {
        let characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        let code = String((0..<6).map { _ in characters.randomElement()! })
        return code
    }

    private func parseHousehold(document: QueryDocumentSnapshot) -> Household? {
        let data = document.data()

        guard let idString = data["id"] as? String,
              let id = UUID(uuidString: idString),
              let name = data["name"] as? String,
              let inviteCode = data["inviteCode"] as? String,
              let ownerId = data["ownerId"] as? String,
              let memberIds = data["memberIds"] as? [String],
              let createdAtTimestamp = data["createdAt"] as? Timestamp,
              let updatedAtTimestamp = data["updatedAt"] as? Timestamp else {
            return nil
        }

        return Household(
            id: id,
            name: name,
            inviteCode: inviteCode,
            ownerId: ownerId,
            memberIds: memberIds,
            createdAt: createdAtTimestamp.dateValue(),
            updatedAt: updatedAtTimestamp.dateValue(),
            documentID: document.documentID
        )
    }

    private func parseMember(document: QueryDocumentSnapshot) -> HouseholdMember? {
        let data = document.data()

        guard let idString = data["id"] as? String,
              let id = UUID(uuidString: idString),
              let householdId = data["householdId"] as? String,
              let userId = data["userId"] as? String,
              let userEmail = data["userEmail"] as? String,
              let roleRaw = data["role"] as? String,
              let role = MemberRole(rawValue: roleRaw),
              let joinedAtTimestamp = data["joinedAt"] as? Timestamp else {
            return nil
        }

        return HouseholdMember(
            id: id,
            householdId: householdId,
            userId: userId,
            userEmail: userEmail,
            role: role,
            joinedAt: joinedAtTimestamp.dateValue(),
            documentID: document.documentID
        )
    }
}