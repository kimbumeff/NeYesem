import XCTest
@testable import NeYesem

final class HouseholdServiceTests: XCTestCase {
    var mockService: MockHouseholdService!

    override func setUp() {
        super.setUp()
        mockService = MockHouseholdService()
    }

    override func tearDown() {
        mockService = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockHousehold(
        id: UUID = UUID(),
        name: String = "Test Household",
        inviteCode: String = "ABC123",
        ownerId: String = "user123",
        memberIds: [String] = ["user123"]
    ) -> Household {
        return Household(
            id: id,
            name: name,
            inviteCode: inviteCode,
            ownerId: ownerId,
            memberIds: memberIds,
            createdAt: Date(),
            updatedAt: Date(),
            documentID: "household_\(id.uuidString)"
        )
    }

    private func createMockMember(
        id: UUID = UUID(),
        householdId: String = "household123",
        userId: String = "user123",
        userEmail: String = "test@example.com",
        role: MemberRole = .member
    ) -> HouseholdMember {
        return HouseholdMember(
            id: id,
            householdId: householdId,
            userId: userId,
            userEmail: userEmail,
            role: role,
            joinedAt: Date(),
            documentID: "member_\(id.uuidString)"
        )
    }

    // MARK: - Generate Invite Code Tests

    func test_generateInviteCode_returnsCorrectLength() {
        let code = mockService.generateInviteCode()

        XCTAssertEqual(code.count, 6)
    }

    func test_generateInviteCode_containsOnlyValidCharacters() {
        let code = mockService.generateInviteCode()
        let validCharacters = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

        XCTAssertTrue(code.unicodeScalars.allSatisfy { validCharacters.contains($0) })
    }

    func test_generateInviteCode_isUppercase() {
        let code = mockService.generateInviteCode()

        XCTAssertEqual(code, code.uppercased())
    }

    // MARK: - Create Household Tests

    func test_createHousehold_success_setsCurrentHousehold() {
        let expectation = XCTestExpectation(description: "Create household")
        let household = createMockHousehold()

        mockService.createHousehold(name: "New Household") { result in
            switch result {
            case .success(let h):
                XCTAssertEqual(h.name, "New Household")
                XCTAssertEqual(h.inviteCode, "TEST123") // From mock
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_createHousehold_callsOnCreateHouseholdCallback() {
        let expectation = XCTestExpectation(description: "Callback called")
        mockService.onCreateHousehold = { name in
            XCTAssertEqual(name, "New Household")
            expectation.fulfill()
        }

        mockService.createHousehold(name: "New Household") { _ in }
        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Join Household Tests

    func test_joinHousehold_success_setsCurrentHousehold() {
        let expectation = XCTestExpectation(description: "Join household")
        let household = createMockHousehold()
        mockService.joinHouseholdResult = .success(household)

        mockService.joinHousehold(inviteCode: "xyz789") { result in
            switch result {
            case .success(let h):
                XCTAssertEqual(h.name, "Test Household")
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_joinHousehold_normalizesCodeToUppercase() {
        let expectation = XCTestExpectation(description: "Join household")
        mockService.joinHousehold(inviteCode: "abc123") { _ in
            XCTAssertEqual(self.mockService.lastJoinedCode, "ABC123")
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Fetch User Households Tests

    func test_fetchUserHouseholds_callsCallback() {
        let expectation = XCTestExpectation(description: "Fetch user households")
        mockService.fetchUserHouseholdsCalled = { userId in
            XCTAssertEqual(userId, "user123")
            expectation.fulfill()
        }

        mockService.fetchUserHouseholds(userId: "user123") { _ in }
        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Update Household Tests

    func test_updateHousehold_success_updatesHousehold() {
        let expectation = XCTestExpectation(description: "Update household")
        let household = createMockHousehold(name: "Original Name")
        mockService.updateHouseholdResult = .success(())

        var updatedHousehold = household
        updatedHousehold.name = "Updated Name"

        mockService.updateHousehold(updatedHousehold) { result in
            switch result {
            case .success():
                XCTAssertEqual(self.mockService.updatedHousehold?.name, "Updated Name")
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Delete Household Tests

    func test_deleteHousehold_success_removesHousehold() {
        let expectation = XCTestExpectation(description: "Delete household")
        let household = createMockHousehold(documentID: "household123")

        mockService.deleteHousehold(householdId: "household123") { result in
            switch result {
            case .success():
                XCTAssertTrue(self.mockService.deletedHouseholdIds.contains("household123"))
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Invite Member Tests

    func test_inviteMember_callsService() {
        let expectation = XCTestExpectation(description: "Invite member")
        mockService.inviteMemberResult = .success(
            HouseholdMember(
                id: UUID(), householdId: "h1", userId: "u1", userEmail: "new@example.com",
                role: .admin, joinedAt: Date(), documentID: "m1"
            )
        )

        mockService.inviteMember(householdId: "h1", email: "new@example.com", role: .admin) { result in
            switch result {
            case .success(let member):
                XCTAssertEqual(member.userEmail, "new@example.com")
                XCTAssertEqual(member.role, .admin)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    func test_inviteMember_storesInvitedEmailAndRole() {
        let expectation = XCTestExpectation(description: "Invite member")
        mockService.inviteMember(householdId: "h1", email: "test@example.com", role: .member) { _ in
            XCTAssertEqual(self.mockService.invitedEmail, "test@example.com")
            XCTAssertEqual(self.mockService.invitedRole, .member)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Remove Member Tests

    func test_removeMember_removesMember() {
        let expectation = XCTestExpectation(description: "Remove member")
        mockService.removeMemberResult = .success(())

        mockService.removeMember(householdId: "h1", memberId: "m1") { result in
            switch result {
            case .success():
                XCTAssertTrue(self.mockService.removedMemberIds.contains("m1"))
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Update Member Role Tests

    func test_updateMemberRole_updatesRole() {
        let expectation = XCTestExpectation(description: "Update member role")
        mockService.updateMemberRoleResult = .success(())

        mockService.updateMemberRole(householdId: "h1", memberId: "m1", role: .admin) { result in
            switch result {
            case .success():
                XCTAssertEqual(self.mockService.updatedMemberRole, .admin)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - Listen Tests

    func test_listenToHousehold_callsCompletion() {
        let expectation = XCTestExpectation(description: "Listen to household")
        let household = createMockHousehold()
        mockService.mockHousehold = household

        let registration = mockService.listenToHousehold(householdId: "h1") { result in
            switch result {
            case .success(let h):
                XCTAssertEqual(h.id, household.id)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        XCTAssertNotNil(registration)
        wait(for: [expectation], timeout: 1.0)
        registration.remove()
    }

    func test_listenToHouseholdMembers_callsCompletion() {
        let expectation = XCTestExpectation(description: "Listen to household members")
        let members = [createMockMember(userEmail: "user1@example.com"), createMockMember(userEmail: "user2@example.com")]
        mockService.mockMembers = members

        let registration = mockService.listenToHouseholdMembers(householdId: "h1") { result in
            switch result {
            case .success(let m):
                XCTAssertEqual(m.count, 2)
            case .failure(let error):
                XCTFail("Expected success but got \(error)")
            }
            expectation.fulfill()
        }

        XCTAssertNotNil(registration)
        wait(for: [expectation], timeout: 1.0)
        registration.remove()
    }
}

// MARK: - Extended Mock Household Service with mockHousehold/mockMembers
final class MockHouseholdService: HouseholdServiceProtocol {
    var createHouseholdResult: Result<Household, Error> = .success(Household(
        id: UUID(), name: "Test", inviteCode: "ABC123", ownerId: "user123", memberIds: ["user123"],
        createdAt: Date(), updatedAt: Date(), documentID: "doc123"
    ))
    var joinHouseholdResult: Result<Household, Error> = .success(Household(
        id: UUID(), name: "Test", inviteCode: "ABC123", ownerId: "user123", memberIds: ["user123"],
        createdAt: Date(), updatedAt: Date(), documentID: "doc123"
    ))
    var fetchUserHouseholdsResult: Result<[Household], Error> = .success([])
    var updateHouseholdResult: Result<Void, Error> = .success(())
    var deleteHouseholdResult: Result<Void, Error> = .success(())
    var inviteMemberResult: Result<HouseholdMember, Error> = .success(HouseholdMember(
        id: UUID(), householdId: "h1", userId: "u1", userEmail: "e@e.com", role: .member, joinedAt: Date(), documentID: "m1"
    ))
    var removeMemberResult: Result<Void, Error> = .success(())
    var updateMemberRoleResult: Result<Void, Error> = .success(())

    var mockHousehold: Household?
    var mockMembers: [HouseholdMember] = []

    var fetchUserHouseholdsCalled: ((String) -> Void)?
    var onCreateHousehold: ((String) -> Void)?
    var onJoinHousehold: ((String) -> Void)?
    var lastJoinedCode: String = ""
    var deletedHouseholdIds: [String] = []
    var removedMemberIds: [String] = []
    var updatedHousehold: Household?
    var invitedEmail: String = ""
    var invitedRole: MemberRole = .member
    var updatedMemberRole: MemberRole = .member

    func createHousehold(name: String, completion: @escaping (Result<Household, Error>) -> Void) {
        onCreateHousehold?(name)
        completion(createHouseholdResult)
    }

    func joinHousehold(inviteCode: String, completion: @escaping (Result<Household, Error>) -> Void) {
        lastJoinedCode = inviteCode.uppercased()
        onJoinHousehold?(inviteCode.uppercased())
        completion(joinHouseholdResult)
    }

    func fetchHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) {
        if let h = mockHousehold {
            completion(.success(h))
        } else {
            completion(.failure(NSError(domain: "Mock", code: -1)))
        }
    }

    func fetchUserHouseholds(userId: String, completion: @escaping (Result<[Household], Error>) -> Void) {
        fetchUserHouseholdsCalled?(userId)
        completion(fetchUserHouseholdsResult)
    }

    func updateHousehold(_ household: Household, completion: @escaping (Result<Void, Error>) -> Void) {
        updatedHousehold = household
        completion(updateHouseholdResult)
    }

    func deleteHousehold(householdId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        deletedHouseholdIds.append(householdId)
        completion(deleteHouseholdResult)
    }

    func inviteMember(householdId: String, email: String, role: MemberRole, completion: @escaping (Result<HouseholdMember, Error>) -> Void) {
        invitedEmail = email
        invitedRole = role
        completion(inviteMemberResult)
    }

    func removeMember(householdId: String, memberId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        removedMemberIds.append(memberId)
        completion(removeMemberResult)
    }

    func updateMemberRole(householdId: String, memberId: String, role: MemberRole, completion: @escaping (Result<Void, Error>) -> Void) {
        updatedMemberRole = role
        completion(updateMemberRoleResult)
    }

    func listenToHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) -> ListenerRegistration {
        if let h = mockHousehold {
            completion(.success(h))
        } else {
            completion(.failure(NSError(domain: "Mock", code: -1)))
        }
        return MockListenerRegistration()
    }

    func listenToHouseholdMembers(householdId: String, completion: @escaping (Result<[HouseholdMember], Error>) -> Void) -> ListenerRegistration {
        completion(.success(mockMembers))
        return MockListenerRegistration()
    }

    func generateInviteCode() -> String {
        return "TEST123"
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}