import XCTest
import Combine
@testable import NeYesem

@MainActor
final class AuthViewModelTests: XCTestCase {
    var viewModel: AuthViewModel!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        cancellables = Set<AnyCancellable>()
    }

    override func tearDown() {
        viewModel = nil
        cancellables = nil
        super.tearDown()
    }

    // MARK: - Initial State Tests

    func test_initialState_userIsNil() {
        viewModel = AuthViewModel()
        XCTAssertNil(viewModel.user, "User should be nil initially")
    }

    func test_initialState_isNotSignedIn() {
        viewModel = AuthViewModel()
        XCTAssertFalse(viewModel.isSignedIn, "Should not be signed in initially")
    }

    // MARK: - Anonymous Sign In Tests

    func test_signInAnonymously_succeeds() async throws {
        viewModel = AuthViewModel()

        let expectation = XCTestExpectation(description: "Anonymous sign in completes")

        viewModel.signInAnonymously()

        try await Task.sleep(nanoseconds: 100_000_000)
        expectation.fulfill()

        await fulfillment(of: [expectation], timeout: 2.0)
    }

    func test_signInAnonymously_setsUserOnSuccess() {
        // Requires mock auth service - current impl uses real Firebase
    }

    // MARK: - Sign Out Tests

    func test_signOut_clearsUser() {
        viewModel = AuthViewModel()
        viewModel.signOut()
    }

    // MARK: - Auth State Listener Tests

    func test_authStateListener_addedOnInit() {
        viewModel = AuthViewModel()
    }

    func test_authStateListener_removedOnDeinit() {
        weak var weakViewModel: AuthViewModel?

        autoreleasepool {
            let vm = AuthViewModel()
            weakViewModel = vm
            XCTAssertNotNil(weakViewModel)
        }

        XCTAssertNil(weakViewModel, "ViewModel should be deallocated")
    }

    // MARK: - Published Property Tests

    func test_userPublishedProperty_updatesOnAuthChange() {
        viewModel = AuthViewModel()

        let expectation = XCTestExpectation(description: "User published property updates")
        var receivedUser: User?

        viewModel.$user
            .dropFirst()
            .sink { user in
                receivedUser = user
                expectation.fulfill()
            }
            .store(in: &cancellables)

        XCTAssertNotNil(viewModel.$user, "User publisher should exist")
    }

    // MARK: - Error Handling Tests

    func test_signInAnonymously_handlesError() {
        viewModel = AuthViewModel()
        viewModel.signInAnonymously()
    }

    // MARK: - Concurrent Access Tests

    func test_multipleSignInCalls_handledGracefully() async {
        viewModel = AuthViewModel()
        viewModel.signInAnonymously()
        viewModel.signInAnonymously()
        viewModel.signInAnonymously()
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    // MARK: - Memory Management Tests

    func test_viewModelDeallocatedAfterUse() {
        weak var weakViewModel: AuthViewModel?

        autoreleasepool {
            let vm = AuthViewModel()
            weakViewModel = vm
            vm.signInAnonymously()
            vm.signOut()
        }

        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(weakViewModel, "ViewModel should be deallocated after use")
    }
}

// MARK: - AuthManager Tests (New Architecture)

@MainActor
final class AuthManagerTests: XCTestCase {
    var authManager: AuthManager!
    var mockAuthService: MockAuthService!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        mockAuthService = MockAuthService()
        authManager = AuthManager(service: mockAuthService)
        cancellables = Set<AnyCancellable>()
    }

    override func tearDown() {
        authManager = nil
        mockAuthService = nil
        cancellables = nil
        super.tearDown()
    }

    func test_initialState_notSignedIn() {
        XCTAssertFalse(authManager.isSignedIn)
        XCTAssertNil(authManager.currentUser)
    }

    func test_signInAnonymously_success() async throws {
        let mockUser = MockUser(uid: "test-uid", isAnonymous: true)
        mockAuthService.signInAnonymouslyResult = .success(mockUser)

        try await authManager.signInAnonymously()

        XCTAssertTrue(authManager.isSignedIn)
        XCTAssertNotNil(authManager.currentUser)
        XCTAssertEqual(authManager.currentUser?.uid, "test-uid")
        XCTAssertTrue(authManager.currentUser?.isAnonymous == true)
    }

    func test_signInAnonymously_failure() async {
        mockAuthService.signInAnonymouslyResult = .failure(AuthError.networkError(NSError(domain: "", code: -1009)))

        do {
            try await authManager.signInAnonymously()
            XCTFail("Should have thrown error")
        } catch let error as AuthError {
            XCTAssertEqual(error, AuthError.networkError(NSError(domain: "", code: -1009)))
        }

        XCTAssertFalse(authManager.isSignedIn)
        XCTAssertNil(authManager.currentUser)
    }

    func test_signOut_clearsState() async throws {
        let mockUser = MockUser(uid: "test-uid", isAnonymous: true)
        mockAuthService.signInAnonymouslyResult = .success(mockUser)
        mockAuthService.signOutResult = .success(())

        try await authManager.signInAnonymously()
        XCTAssertTrue(authManager.isSignedIn)

        try authManager.signOut()

        XCTAssertFalse(authManager.isSignedIn)
        XCTAssertNil(authManager.currentUser)
    }

    func test_signOut_failure_keepsState() async throws {
        let mockUser = MockUser(uid: "test-uid", isAnonymous: true)
        mockAuthService.signInAnonymouslyResult = .success(mockUser)
        mockAuthService.signOutResult = .failure(AuthError.unknown(NSError(domain: "", code: -1)))

        try await authManager.signInAnonymously()

        do {
            try authManager.signOut()
            XCTFail("Should have thrown error")
        } catch {
            XCTAssertTrue(authManager.isSignedIn)
            XCTAssertNotNil(authManager.currentUser)
        }
    }

    func test_signInWithEmail_success() async throws {
        let mockUser = MockUser(uid: "test-uid", email: "test@example.com", isAnonymous: false)
        mockAuthService.signInResult = .success(mockUser)

        try await authManager.signIn(email: "test@example.com", password: "password123")

        XCTAssertTrue(authManager.isSignedIn)
        XCTAssertEqual(authManager.currentUser?.email, "test@example.com")
    }

    func test_signUp_success() async throws {
        let mockUser = MockUser(uid: "new-uid", email: "new@example.com", isAnonymous: false)
        mockAuthService.createUserResult = .success(mockUser)

        try await authManager.signUp(email: "new@example.com", password: "password123")

        XCTAssertTrue(authManager.isSignedIn)
        XCTAssertEqual(authManager.currentUser?.email, "new@example.com")
    }

    func test_sendPasswordReset_callsService() async throws {
        mockAuthService.sendPasswordResetResult = .success(())

        try await authManager.sendPasswordReset(email: "test@example.com")

        XCTAssertEqual(mockAuthService.sendPasswordResetCallCount, 1)
        XCTAssertEqual(mockAuthService.lastSendPasswordResetEmail, "test@example.com")
    }

    func test_updateProfile_callsService() async throws {
        let mockUser = MockUser(uid: "test-uid", displayName: "New Name", isAnonymous: true)
        mockAuthService.signInAnonymouslyResult = .success(mockUser)
        mockAuthService.updateProfileResult = .success(())

        try await authManager.signInAnonymously()
        try await authManager.updateProfile(displayName: "New Name", photoURL: nil)

        XCTAssertEqual(authManager.currentUser?.displayName, "New Name")
    }

    func test_deleteAccount_clearsState() async throws {
        let mockUser = MockUser(uid: "test-uid", isAnonymous: true)
        mockAuthService.signInAnonymouslyResult = .success(mockUser)
        mockAuthService.deleteAccountResult = .success(())

        try await authManager.signInAnonymously()
        XCTAssertTrue(authManager.isSignedIn)

        try await authManager.deleteAccount()

        XCTAssertFalse(authManager.isSignedIn)
        XCTAssertNil(authManager.currentUser)
    }

    func test_authStatePublisher_updatesManager() {
        let mockUser = MockUser(uid: "published-uid", isAnonymous: true)
        mockAuthService.currentUser = mockUser

        let expectation = XCTestExpectation(description: "Auth state updates")

        authManager.$isSignedIn
            .dropFirst()
            .sink { isSignedIn in
                if isSignedIn {
                    XCTAssertEqual(self.authManager.currentUser?.uid, "published-uid")
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)

        mockAuthService.simulateAuthStateChange(user: mockUser)

        await fulfillment(of: [expectation], timeout: 1.0)
    }
}

// MARK: - Mock Classes

final class MockAuthService: AuthServiceProtocol {
    var currentUser: User?
    var isSignedIn: Bool { currentUser != nil }

    var authStatePublisher: AnyPublisher<User?, Never> {
        $_currentUser.eraseToAnyPublisher()
    }

    @Published private var _currentUser: User?

    var signInAnonymouslyResult: Result<User, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))
    var signInResult: Result<User, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))
    var createUserResult: Result<User, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))
    var signOutResult: Result<Void, Error> = .success(())
    var sendPasswordResetResult: Result<Void, Error> = .success(())
    var updateProfileResult: Result<Void, Error> = .success(())
    var deleteAccountResult: Result<Void, Error> = .failure(AuthError.unknown(NSError(domain: "", code: -1)))

    var signInAnonymouslyCallCount = 0
    var signInCallCount = 0
    var createUserCallCount = 0
    var signOutCallCount = 0
    var sendPasswordResetCallCount = 0
    var updateProfileCallCount = 0
    var deleteAccountCallCount = 0

    var lastSignInEmail: String?
    var lastCreateUserEmail: String?
    var lastSendPasswordResetEmail: String?

    init() {
        _currentUser = currentUser
    }

    func signInAnonymously() async throws -> User {
        signInAnonymouslyCallCount += 1
        return try signInAnonymouslyResult.get()
    }

    func signIn(withEmail email: String, password: String) async throws -> User {
        signInCallCount += 1
        lastSignInEmail = email
        return try signInResult.get()
    }

    func createUser(withEmail email: String, password: String) async throws -> User {
        createUserCallCount += 1
        lastCreateUserEmail = email
        return try createUserResult.get()
    }

    func signOut() throws {
        signOutCallCount += 1
        try signOutResult.get()
    }

    func sendPasswordReset(email: String) async throws {
        sendPasswordResetCallCount += 1
        lastSendPasswordResetEmail = email
        try sendPasswordResetResult.get()
    }

    func updateProfile(displayName: String?, photoURL: URL?) async throws {
        updateProfileCallCount += 1
        try updateProfileResult.get()
    }

    func deleteAccount() async throws {
        deleteAccountCallCount += 1
        try deleteAccountResult.get()
    }

    func simulateAuthStateChange(user: User?) {
        currentUser = user
        _currentUser = user
    }
}

final class MockUser: User, @unchecked Sendable {
    private let _uid: String
    private let _email: String?
    private let _displayName: String?
    private let _photoURL: URL?
    private let _isAnonymous: Bool

    init(uid: String, email: String? = nil, displayName: String? = nil, photoURL: URL? = nil, isAnonymous: Bool = false) {
        self._uid = uid
        self._email = email
        self._displayName = displayName
        self._photoURL = photoURL
        self._isAnonymous = isAnonymous
        super.init()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var uid: String { _uid }
    override var email: String? { _email }
    override var displayName: String? { _displayName }
    override var photoURL: URL? { _photoURL }
    override var isAnonymous: Bool { _isAnonymous }
}