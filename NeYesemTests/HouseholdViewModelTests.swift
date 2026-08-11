import XCTest
import Combine
import FirebaseAuth
@testable import NeYesem

@MainActor
final class HouseholdViewModelTests: XCTestCase {
    var viewModel: HouseholdViewModel!
    var mockAuthManager: AuthManager!
    var mockHouseholdService: MockHouseholdService!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockAuthManager = AuthManager.shared
        mockHouseholdService = MockHouseholdService()
        cancellables = Set<AnyCancellable>()

        viewModel = HouseholdViewModel(
            authManager: mockAuthManager,
            householdService: mockHouseholdService
        )
    }

    override func tearDown() {
        viewModel = nil
        mockAuthManager = nil
        mockHouseholdService = nil
        cancellables = nil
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

    private func setMockAuthUser(uid: String = "user123", email: String = "test@example.com") {
        let mockUser = MockFirebaseUser(uid: uid, email: email)
        mockAuthManager.currentUser = mockUser
        mockAuthManager.isSignedIn = true
    }

    // MARK: - Initial State Tests

    func test_initialState_allNil() {
        XCTAssertNil(viewModel.currentHousehold)
        XCTAssertTrue(viewModel.householdMembers.isEmpty)
        XCTAssertTrue(viewModel.userHouseholds.isEmpty)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - Auth Listener Tests

    func test_authListener_signIn_fetchesUserHouseholds() {
        let expectation = XCTestExpectation(description: "fetchUserHouseholds called")
        mockHouseholdService.fetchUserHouseholdsCalled = { userId in
            XCTAssertEqual(userId, "user123")
            expectation.fulfill()
        }

        setMockAuthUser()

        wait(for: [expectation], timeout: 1.0)
    }

    func test_authListener_signOut_clearsState() {
        setMockAuthUser()

        let household = createMockHousehold()
        viewModel.currentHousehold = household
        viewModel.householdMembers = [createMockMember()]

        mockAuthManager.currentUser = nil
        mockAuthManager.isSignedIn = false

        XCTAssertNil(viewModel.currentHousehold)
        XCTAssertTrue(viewModel.householdMembers.isEmpty)
    }

    // MARK: - Create Household Tests

    func test_createHousehold_emptyName_showsError() {
        setMockAuthUser()

        viewModel.createHousehold(name: "")
        viewModel.createHousehold(name: "   ")

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("boş olamaz") == true)
    }

    func test_createHousehold_validName_callsService() {
        setMockAuthUser()
        let household = createMockHousehold()
        mockHouseholdService.createHouseholdResult = .success(household)

        let expectation = XCTestExpectation(description: "createHousehold completed")
        mockHouseholdService.onCreateHousehold = { name in
            XCTAssertEqual(name, "New Household")
            expectation.fulfill()
        }

        viewModel.createHousehold(name: "New Household")

        wait(for: [expectation], timeout: 1.0)
        XCTAssertFalse(viewModel.isLoading)
    }

    func test_createHousehold_serviceFailure_showsError() {
        setMockAuthUser()
        mockHouseholdService.createHouseholdResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Network error"]))

        viewModel.createHousehold(name: "Test")

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("Network") == true || viewModel.errorMessage?.contains("oluşturulamadı") == true)
    }

    // MARK: - Join Household Tests

    func test_joinHousehold_emptyCode_showsError() {
        setMockAuthUser()

        viewModel.joinHousehold(inviteCode: "")
        viewModel.joinHousehold(inviteCode: "   ")

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("boş olamaz") == true)
    }

    func test_joinHousehold_validCode_callsService() {
        setMockAuthUser()
        let household = createMockHousehold()
        mockHouseholdService.joinHouseholdResult = .success(household)

        let expectation = XCTestExpectation(description: "joinHousehold completed")
        mockHouseholdService.onJoinHousehold = { code in
            XCTAssertEqual(code, "XYZ789")
            expectation.fulfill()
        }

        viewModel.joinHousehold(inviteCode: "xyz789")

        wait(for: [expectation], timeout: 1.0)
        XCTAssertFalse(viewModel.isLoading)
    }

    func test_joinHousehold_normalizesCode() {
        setMockAuthUser()
        mockHouseholdService.joinHouseholdResult = .success(createMockHousehold())

        viewModel.joinHousehold(inviteCode: "abc123")

        XCTAssertEqual(mockHouseholdService.lastJoinCode, "ABC123")
    }

    func test_joinHousehold_serviceFailure_showsError() {
        setMockAuthUser()
        mockHouseholdService.joinHouseholdResult = .failure(NSError(domain: "Test", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid code"]))

        viewModel.joinHousehold(inviteCode: "ABC123")

        XCTAssertNotNil(viewModel.errorMessage)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocated_cancelsSubscriptions() {
        weak var weakViewModel: HouseholdViewModel?
        weak var weakService: MockHouseholdService?

        autoreleasepool {
            let service = MockHouseholdService()
            weakService = service
            let vm = HouseholdViewModel(
                authManager: AuthManager.shared,
                householdService: service
            )
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
            XCTAssertNotNil(weakService)
        }

        XCTAssertNil(weakViewModel)
        XCTAssertNil(weakService)
    }

    // MARK: - Published Property Tests

    func test_currentHouseholdPublisher_emitsChanges() {
        let expectation = XCTestExpectation(description: "Current household published")
        var receivedHouseholds: [Household?] = []

        viewModel.$currentHousehold
            .dropFirst()
            .sink { household in
                receivedHouseholds.append(household)
                if receivedHouseholds.count >= 1 { expectation.fulfill() }
            }
            .store(in: &cancellables)

        let household = createMockHousehold()
        viewModel.currentHousehold = household

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(receivedHouseholds.count, 1)
        XCTAssertEqual(receivedHouseholds.last??.id, household.id)
    }
}

// MARK: - Mock Classes

final class MockFirebaseUser: User {
    private let _uid: String
    private let _email: String?

    init(uid: String, email: String?) {
        self._uid = uid
        self._email = email
        super.init()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var uid: String { _uid }
    override var email: String? { _email }
}

final class MockHouseholdService: HouseholdServiceProtocol {
    var createHouseholdResult: Result<Household, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))
    var joinHouseholdResult: Result<Household, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))
    var fetchUserHouseholdsResult: Result<[Household], Error> = .success([])
    var fetchHouseholdMembersResult: Result<[HouseholdMember], Error> = .success([])
    var updateMemberRoleResult: Result<Void, Error> = .success(())
    var removeMemberResult: Result<Void, Error> = .success(())
    var leaveHouseholdResult: Result<Void, Error> = .success(())

    var onCreateHousehold: ((String) -> Void)?
    var onJoinHousehold: ((String) -> Void)?
    var fetchUserHouseholdsCalled: ((String) -> Void)?
    var lastJoinCode: String?

    func createHousehold(name: String, ownerId: String, completion: @escaping (Result<Household, Error>) -> Void) {
        onCreateHousehold?(name)
        completion(createHouseholdResult)
    }

    func joinHousehold(inviteCode: String, userId: String, completion: @escaping (Result<Household, Error>) -> Void) {
        lastJoinCode = inviteCode.uppercased()
        onJoinHousehold?(inviteCode)
        completion(joinHouseholdResult)
    }

    func fetchUserHouseholds(userId: String, completion: @escaping (Result<[Household], Error>) -> Void) {
        fetchUserHouseholdsCalled?(userId)
        completion(fetchUserHouseholdsResult)
    }

    func fetchHouseholdMembers(householdId: String, completion: @escaping (Result<[HouseholdMember], Error>) -> Void) {
        completion(fetchHouseholdMembersResult)
    }

    func updateMemberRole(householdId: String, memberId: String, role: MemberRole, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(updateMemberRoleResult)
    }

    func removeMember(householdId: String, memberId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(removeMemberResult)
    }

    func leaveHousehold(householdId: String, userId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(leaveHouseholdResult)
    }

    func listenToHousehold(householdId: String, completion: @escaping (Result<Household, Error>) -> Void) -> ListenerRegistration {
        completion(.success(Household(id: UUID(), name: "Test", inviteCode: "ABC123", ownerId: "user123", memberIds: ["user123"], createdAt: Date(), updatedAt: Date(), documentID: nil)))
        return MockListenerRegistration()
    }

    func listenToHouseholdMembers(householdId: String, completion: @escaping (Result<[HouseholdMember], Error>) -> Void) -> ListenerRegistration {
        completion(.success([]))
        return MockListenerRegistration()
    }
}

final class MockListenerRegistration: ListenerRegistration {
    func remove() {}
}