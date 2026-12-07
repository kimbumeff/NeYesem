import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import Foundation
import Observation
import os

struct AccountUser: Equatable {
    let uid: String
    let displayName: String?
    let email: String?
}

/// Sign in with Apple via Firebase Auth. When Firebase is not configured for this build (no
/// GoogleService-Info.plist, or UI testing) the state is `.unavailable` and the app stays local-only.
@MainActor
@Observable
final class AccountService {
    enum State: Equatable {
        case unavailable
        case signedOut
        case signedIn(AccountUser)
    }

    private(set) var state: State
    private(set) var isWorking = false
    /// Human-readable problem to show in UI; never a raw error.
    var errorMessage: String?

    private var authHandle: AuthStateDidChangeListenerHandle?
    private var pendingNonce: String?
    private let logger = Logger(subsystem: "com.neyesem.app", category: "Account")

    init(isAvailable: Bool) {
        state = isAvailable ? .signedOut : .unavailable
    }

    var signedInUID: String? {
        if case let .signedIn(user) = state { return user.uid }
        return nil
    }

    /// Configures Firebase if this build ships a config file. Skipped for UI tests so they never
    /// touch the network.
    static func configureFirebaseIfPossible() -> Bool {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTesting"),
              Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return false }
        if FirebaseApp.app() == nil {
            // App Check must be installed before Firebase is configured.
            AppCheckSetup.install()
            FirebaseApp.configure()
        }
        return true
    }

    func start() {
        guard state != .unavailable, authHandle == nil else { return }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let account = user.map { AccountUser(uid: $0.uid, displayName: $0.displayName, email: $0.email) }
            Task { @MainActor in
                self?.state = account.map(State.signedIn) ?? .signedOut
            }
        }
    }

    // MARK: Sign in with Apple

    /// Call from `SignInWithAppleButton`'s `onRequest`.
    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        pendingNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func signIn(with result: Result<ASAuthorization, Error>) async {
        guard let apple = appleCredential(from: result) else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await Auth.auth().signIn(with: apple.credential)
        } catch {
            report(error, "Giriş yapılamadı. Lütfen tekrar dene.")
        }
    }

    func signOut() {
        do {
            try Auth.auth().signOut()
        } catch {
            report(error, "Çıkış yapılamadı. Lütfen tekrar dene.")
        }
    }

    /// Apple requires in-app account deletion. Re-verifies with Apple (Firebase needs a recent
    /// sign-in), deletes the cloud data, revokes the Apple token, then deletes the account.
    /// Returns true when the account is gone.
    func deleteAccount(with result: Result<ASAuthorization, Error>, deleteData: () async throws -> Void) async -> Bool {
        guard let apple = appleCredential(from: result), let user = Auth.auth().currentUser else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await user.reauthenticate(with: apple.credential)
            try await deleteData()
            if let code = apple.authorizationCode {
                try await Auth.auth().revokeToken(withAuthorizationCode: code)
            }
            try await user.delete()
            return true
        } catch let error as HouseholdError {
            errorMessage = error.message
            return false
        } catch {
            report(error, "Hesap silinemedi. İnternet bağlantını kontrol edip tekrar dene.")
            return false
        }
    }

    // MARK: Helpers

    private struct AppleCredential {
        let credential: AuthCredential
        let authorizationCode: String?
    }

    /// Nil when the user cancelled or Apple returned something unusable (already reported).
    private func appleCredential(from result: Result<ASAuthorization, Error>) -> AppleCredential? {
        defer { pendingNonce = nil }
        switch result {
        case let .failure(error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                report(error, "Apple ile giriş tamamlanamadı. Lütfen tekrar dene.")
            }
            return nil
        case let .success(authorization):
            guard let appleID = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = pendingNonce,
                  let tokenData = appleID.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                report(nil, "Apple ile giriş tamamlanamadı. Lütfen tekrar dene.")
                return nil
            }
            let code = appleID.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: nonce, fullName: appleID.fullName)
            return AppleCredential(credential: credential, authorizationCode: code)
        }
    }

    private func report(_ error: Error?, _ message: String) {
        logger.error("\(message, privacy: .public) \(error.map { String(describing: $0) } ?? "", privacy: .public)")
        errorMessage = message
    }

    private static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in charset[Int.random(in: 0..<charset.count, using: &generator)] })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
