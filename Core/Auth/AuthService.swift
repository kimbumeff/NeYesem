//
//  AuthService.swift
//  CoreAuth
//
//  Created by Dev User on 2026-08-03.
//  Copyright © 2026 NeYesem. All rights reserved.
//
// Importers/Callers: AuthManager (facade), ViewModels (MainTabView, SettingsView, HouseholdViewModel, etc.), BackupService
// Affected API: LocalAuthentication (LAContext), FirebaseAuth, Combine
// Data Schemas: AuthError, AuthUserProvider, User (Firebase)
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et.

import Foundation
import FirebaseAuth
import Combine
import LocalAuthentication

// MARK: - Auth Protocols

public protocol AuthServiceProtocol: Sendable {
    var currentUser: User? { get }
    var isSignedIn: Bool { get }
    var authStatePublisher: AnyPublisher<User?, Never> { get }

    func signInAnonymously() async throws -> User
    func signIn(withEmail email: String, password: String) async throws -> User
    func createUser(withEmail email: String, password: String) async throws -> User
    func signOut() throws
    func sendPasswordReset(email: String) async throws
    func updateProfile(displayName: String?, photoURL: URL?) async throws
    func deleteAccount() async throws
}

/// Biometric authentication protocol for sensitive operations
public protocol BiometricAuthProtocol: Sendable {
    var isBiometricAvailable: Bool { get }
    var biometricType: LABiometryType { get }

    func authenticate(reason: String) async throws -> Bool
    func authenticateWithFallback(reason: String, fallbackTitle: String?) async throws -> Bool
}

public protocol AuthUserProvider: Sendable {
    var uid: String { get }
    var email: String? { get }
    var displayName: String? { get }
    var photoURL: URL? { get }
    var isAnonymous: Bool { get }
}

// MARK: - Auth Errors

public enum AuthError: LocalizedError {
    case notSignedIn
    case invalidCredentials
    case emailAlreadyInUse
    case weakPassword
    case networkError(Error)
    case biometricNotAvailable
    case biometricNotEnrolled
    case biometricFailed(Error)
    case biometricCancelled
    case biometricLockout
    case unknown(Error)

    public var errorDescription: String? {
        switch self {
        case .notSignedIn:
            return "Kullanıcı oturumu açık değil"
        case .invalidCredentials:
            return "Geçersiz kimlik bilgileri"
        case .emailAlreadyInUse:
            return "Bu e-posta adresi zaten kullanımda"
        case .weakPassword:
            return "Şifre çok zayıf (en az 6 karakter)"
        case .networkError(let error):
            return "Ağ hatası: \(error.localizedDescription)"
        case .biometricNotAvailable:
            return "Biyometrik kimlik doğrulama bu cihazda kullanılamıyor"
        case .biometricNotEnrolled:
            return "Biyometrik kimlik (Face ID / Touch ID) ayarlanmamış. Ayarlar'dan ekleyin."
        case .biometricFailed(let error):
            return "Biyometrik doğrulama başarısız: \(error.localizedDescription)"
        case .biometricCancelled:
            return "Biyometrik doğrulama iptal edildi"
        case .biometricLockout:
            return "Çok fazla başarısız deneme. Biyometrik kilitli. Şifre ile giriş yapın."
        case .unknown(let error):
            return "Bilinmeyen hata: \(error.localizedDescription)"
        }
    }
}

// MARK: - Firebase Auth User Wrapper

extension User: AuthUserProvider {
    public var uid: String { self.uid }
    public var email: String? { self.email }
    public var displayName: String? { self.displayName }
    public var photoURL: URL? { self.photoURL }
    public var isAnonymous: Bool { self.isAnonymous }
}

// MARK: - Biometric Authentication Service

@MainActor
public final class BiometricAuthService: BiometricAuthProtocol, ObservableObject {
    public static let shared = BiometricAuthService()

    private let context = LAContext()

    public var isBiometricAvailable: Bool {
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    public var biometricType: LABiometryType {
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return context.biometryType
    }

    public var biometricTypeDescription: String {
        switch biometricType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        case .none: return "Yok"
        @unknown default: return "Bilinmeyen"
        }
    }

    private init() {}

    public func authenticate(reason: String) async throws -> Bool {
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            if let error = error {
                throw mapLAError(error)
            }
            throw AuthError.biometricNotAvailable
        }

        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
            return success
        } catch {
            throw mapLAError(error as NSError)
        }
    }

    public func authenticateWithFallback(reason: String, fallbackTitle: String? = nil) async throws -> Bool {
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if let error = error {
                throw mapLAError(error)
            }
            throw AuthError.biometricNotAvailable
        }

        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return success
        } catch {
            throw mapLAError(error as NSError)
        }
    }

    private func mapLAError(_ error: NSError) -> AuthError {
        switch LAError.Code(rawValue: error.code) {
        case .biometryNotAvailable:
            return .biometricNotAvailable
        case .biometryNotEnrolled:
            return .biometricNotEnrolled
        case .authenticationFailed:
            return .biometricFailed(error)
        case .userCancel, .userFallback:
            return .biometricCancelled
        case .biometryLockout:
            return .biometricLockout
        default:
            return .biometricFailed(error)
        }
    }
}

// MARK: - Firebase Auth Implementation

final class FirebaseAuthService: AuthServiceProtocol {
    static let shared = FirebaseAuthService()

    private let auth = Auth.auth()
    private var authStateHandle: AuthStateDidChangeListenerHandle?

    @Published private var _currentUser: User?
    public var currentUser: User? { _currentUser }
    public var isSignedIn: Bool { _currentUser != nil }

    public var authStatePublisher: AnyPublisher<User?, Never> {
        $_currentUser.eraseToAnyPublisher()
    }

    private init() {
        authStateHandle = auth.addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?._currentUser = user
            }
        }
    }

    deinit {
        if let handle = authStateHandle {
            auth.removeStateDidChangeListener(handle)
        }
    }

    func signInAnonymously() async throws -> User {
        do {
            let result = try await auth.signInAnonymously()
            return result.user
        } catch {
            throw mapError(error)
        }
    }

    func signIn(withEmail email: String, password: String) async throws -> User {
        do {
            let result = try await auth.signIn(withEmail: email, password: password)
            return result.user
        } catch {
            throw mapError(error)
        }
    }

    func createUser(withEmail email: String, password: String) async throws -> User {
        do {
            let result = try await auth.createUser(withEmail: email, password: password)
            return result.user
        } catch {
            throw mapError(error)
        }
    }

    func signOut() throws {
        do {
            try auth.signOut()
        } catch {
            throw mapError(error)
        }
    }

    func sendPasswordReset(email: String) async throws {
        do {
            try await auth.sendPasswordReset(withEmail: email)
        } catch {
            throw mapError(error)
        }
    }

    func updateProfile(displayName: String?, photoURL: URL?) async throws {
        guard let user = auth.currentUser else {
            throw AuthError.notSignedIn
        }

        let changeRequest = user.createProfileChangeRequest()
        if let displayName = displayName {
            changeRequest.displayName = displayName
        }
        if let photoURL = photoURL {
            changeRequest.photoURL = photoURL
        }

        do {
            try await changeRequest.commitChanges()
            await Task { @MainActor in
                self._currentUser = auth.currentUser
            }.value
        } catch {
            throw mapError(error)
        }
    }

    func deleteAccount() async throws {
        guard let user = auth.currentUser else {
            throw AuthError.notSignedIn
        }

        do {
            try await user.delete()
        } catch {
            throw mapError(error)
        }
    }

    private func mapError(_ error: Error) -> AuthError {
        let nsError = error as NSError
        switch AuthErrorCode(rawValue: nsError.code) {
        case .invalidCredential:
            return .invalidCredentials
        case .emailAlreadyInUse:
            return .emailAlreadyInUse
        case .weakPassword:
            return .weakPassword
        case .networkError:
            return .networkError(error)
        default:
            return .unknown(error)
        }
    }
}

// MARK: - Auth Manager (Facade)

@MainActor
public final class AuthManager: ObservableObject {
    public static let shared = AuthManager()

    private let authService: AuthServiceProtocol
    private let biometricService: BiometricAuthProtocol

    @Published public private(set) var currentUser: User?
    @Published public private(set) var isSignedIn = false

    private var cancellables = Set<AnyCancellable>()

    private init(
        authService: AuthServiceProtocol = FirebaseAuthService.shared,
        biometricService: BiometricAuthProtocol = BiometricAuthService.shared
    ) {
        self.authService = authService
        self.biometricService = biometricService
        self.currentUser = authService.currentUser
        self.isSignedIn = authService.isSignedIn

        authService.authStatePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] user in
                self?.currentUser = user
                self?.isSignedIn = user != nil
            }
            .store(in: &cancellables)
    }

    // MARK: - Auth Operations

    public func signInAnonymously() async throws {
        let user = try await authService.signInAnonymously()
        currentUser = user
        isSignedIn = true
    }

    public func signIn(email: String, password: String) async throws {
        let user = try await authService.signIn(withEmail: email, password: password)
        currentUser = user
        isSignedIn = true
    }

    public func signUp(email: String, password: String) async throws {
        let user = try await authService.createUser(withEmail: email, password: password)
        currentUser = user
        isSignedIn = true
    }

    public func signOut() throws {
        try authService.signOut()
        currentUser = nil
        isSignedIn = false
    }

    public func sendPasswordReset(email: String) async throws {
        try await authService.sendPasswordReset(email: email)
    }

    public func updateProfile(displayName: String?, photoURL: URL?) async throws {
        try await authService.updateProfile(displayName: displayName, photoURL: photoURL)
        currentUser = authService.currentUser
    }

    public func deleteAccount() async throws {
        try await authService.deleteAccount()
        currentUser = nil
        isSignedIn = false
    }

    // MARK: - Biometric Authentication

    /// Check if biometric authentication is available
    public var isBiometricAvailable: Bool {
        biometricService.isBiometricAvailable
    }

    /// Get biometric type description (Face ID, Touch ID, etc.)
    public var biometricTypeDescription: String {
        if let biometricService = biometricService as? BiometricAuthService {
            return biometricService.biometricTypeDescription
        }
        return "Bilinmeyen"
    }

    /// Authenticate with biometrics for sensitive operations
    /// - Parameter reason: Localized reason for authentication
    /// - Returns: True if authentication succeeded
    public func authenticateWithBiometrics(reason: String) async throws -> Bool {
        return try await biometricService.authenticate(reason: reason)
    }

    /// Authenticate with biometrics with device passcode fallback
    /// - Parameter reason: Localized reason for authentication
    /// - Parameter fallbackTitle: Custom title for fallback button
    /// - Returns: True if authentication succeeded
    public func authenticateWithBiometricsOrPasscode(reason: String, fallbackTitle: String? = nil) async throws -> Bool {
        return try await biometricService.authenticateWithFallback(reason: reason, fallbackTitle: fallbackTitle)
    }
}