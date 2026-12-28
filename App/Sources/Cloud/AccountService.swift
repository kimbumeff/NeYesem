import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import Foundation
import GoogleSignIn
import Observation
import os
import UIKit

struct AccountUser: Equatable {
    let uid: String
    let displayName: String?
    let email: String?
}

/// How the signed-in user authenticates; decides how account deletion re-verifies them.
enum SignInProvider: Equatable {
    case apple, email, google
}

/// Fresh proof of identity Firebase needs before deleting an account.
enum Reauthentication {
    case apple(Result<ASAuthorization, Error>)
    case password(String)
    case google
}

/// Sign in with Apple, Google or email/password via Firebase Auth. When Firebase is not configured for this build (no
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
    private(set) var purchaseGeneration = UUID()
    private(set) var isWorking = false
    /// Also blocks a pending household transition from reattaching the kitchen during deletion.
    private(set) var deletingUID: String?
    /// Human-readable problem to show in UI; never a raw error.
    var errorMessage: String?
    /// How the last successful sign-in happened ("apple", "email", "email_new", "google"), for the
    /// Called once when a sign-in created a new account ("apple", "google", "email"), for the
    /// `sign_up` analytics event. Returning users signing in again do not trigger it.
    @ObservationIgnored var onNewAccount: (@MainActor (String) -> Void)?

    private var authHandle: AuthStateDidChangeListenerHandle?
    private var pendingNonce: String?
    private let logger = Logger(subsystem: "com.neyesem.app", category: "Account")

    init(isAvailable: Bool) {
        if isAvailable, let user = Auth.auth().currentUser {
            state = .signedIn(AccountUser(uid: user.uid, displayName: user.displayName, email: user.email))
        } else {
            state = isAvailable ? .signedOut : .unavailable
        }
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
                self?.purchaseGeneration = UUID()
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
            let result = try await Auth.auth().signIn(with: apple.credential)
            if result.additionalUserInfo?.isNewUser == true { onNewAccount?("apple") }
        } catch {
            report(error, String(appLocalized: "Giriş yapılamadı. Lütfen tekrar dene."))
        }
    }

    // MARK: Email and password

    /// Signs in, or creates the account when `isNewAccount`. New accounts get a verification mail.
    func signIn(email rawEmail: String, password: String, isNewAccount: Bool) async {
        let email = rawEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isPlausibleEmail(email) else { errorMessage = String(appLocalized: "Geçerli bir e-posta adresi yaz."); return }
        guard password.count >= Self.minimumPasswordLength else {
            errorMessage = String(appLocalized: "Şifre en az \(Self.minimumPasswordLength) karakter olmalı.")
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            if isNewAccount {
                let result = try await Auth.auth().createUser(withEmail: email, password: password)
                try? await result.user.sendEmailVerification()
                onNewAccount?("email")
            } else {
                try await Auth.auth().signIn(withEmail: email, password: password)
            }
        } catch {
            report(error, Self.emailMessage(for: error, isNewAccount: isNewAccount))
        }
    }

    /// Returns true when the reset mail was requested (Firebase does not reveal unknown addresses).
    func sendPasswordReset(email rawEmail: String) async -> Bool {
        let email = rawEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isPlausibleEmail(email) else { errorMessage = String(appLocalized: "Geçerli bir e-posta adresi yaz."); return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email)
            return true
        } catch {
            report(error, Self.emailMessage(for: error, isNewAccount: false))
            return false
        }
    }

    static let minimumPasswordLength = 6

    static func isPlausibleEmail(_ email: String) -> Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !email.contains(" ")
    }

    private static func emailMessage(for error: Error, isNewAccount: Bool) -> String {
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            return String(appLocalized: "Bir sorun oluştu. Lütfen tekrar dene.")
        }
        switch code {
        case .invalidEmail: return String(appLocalized: "Geçerli bir e-posta adresi yaz.")
        case .emailAlreadyInUse: return String(appLocalized: "Bu e-posta ile zaten bir hesap var. Giriş yapmayı dene.")
        case .weakPassword: return String(appLocalized: "Şifre çok zayıf. Daha uzun bir şifre seç.")
        case .wrongPassword, .userNotFound, .invalidCredential: return String(appLocalized: "E-posta veya şifre hatalı.")
        case .tooManyRequests: return String(appLocalized: "Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.")
        case .networkError: return String(appLocalized: "İnternet bağlantını kontrol edip tekrar dene.")
        case .operationNotAllowed: return String(appLocalized: "E-posta ile giriş şu an kapalı. Apple ile giriş yapabilirsin.")
        default: return isNewAccount ? String(appLocalized: "Hesap oluşturulamadı. Lütfen tekrar dene.") : String(appLocalized: "Giriş yapılamadı. Lütfen tekrar dene.")
        }
    }

    // MARK: Google

    /// The iOS OAuth client id, when this build is configured for Google sign-in: Firebase's
    /// config carries it and the app registers its reversed form as a URL scheme.
    var googleClientID: String? {
        let candidates = [FirebaseApp.app()?.options.clientID, Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String]
        guard let clientID = candidates.compactMap({ $0 }).first(where: { $0.hasSuffix(".apps.googleusercontent.com") }) else { return nil }
        let reversed = clientID.split(separator: ".").reversed().joined(separator: ".")
        let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        let schemes = urlTypes.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        return schemes.contains(reversed) ? clientID : nil
    }

    var isGoogleAvailable: Bool { state != .unavailable && googleClientID != nil }

    /// Completes the Google redirect; returns true when the URL belonged to Google sign-in.
    static func handleOpenURL(_ url: URL) -> Bool {
        GIDSignIn.sharedInstance.handle(url)
    }

    func signInWithGoogle() async {
        isWorking = true
        defer { isWorking = false }
        guard let credential = await googleCredential() else { return }
        do {
            let result = try await Auth.auth().signIn(with: credential)
            if result.additionalUserInfo?.isNewUser == true { onNewAccount?("google") }
        } catch {
            report(error, Self.googleMessage(for: error))
        }
    }

    /// Nil when unavailable or cancelled (anything but a cancel is already reported).
    private func googleCredential() async -> AuthCredential? {
        guard let clientID = googleClientID, let presenter = Self.topViewController() else {
            report(nil, String(appLocalized: "Google ile giriş şu an kullanılamıyor."))
            return nil
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            guard let idToken = result.user.idToken?.tokenString else {
                report(nil, String(appLocalized: "Google ile giriş tamamlanamadı. Lütfen tekrar dene."))
                return nil
            }
            return GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
        } catch {
            if (error as? GIDSignInError)?.code == .canceled {
                return nil
            }
            report(error, String(appLocalized: "Google ile giriş tamamlanamadı. Lütfen tekrar dene."))
            return nil
        }
    }

    private static func googleMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == AuthErrorDomain, AuthErrorCode(rawValue: nsError.code) == .accountExistsWithDifferentCredential {
            return String(appLocalized: "Bu e-posta başka bir giriş yöntemiyle kayıtlı. O yöntemle giriş yap.")
        }
        return String(appLocalized: "Google ile giriş tamamlanamadı. Lütfen tekrar dene.")
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: Session

    /// The provider the current user signed in with (Apple when unknown, the original default).
    var signInProvider: SignInProvider {
        let ids = Auth.auth().currentUser?.providerData.map(\.providerID) ?? []
        if ids.contains("apple.com") { return .apple }
        if ids.contains("google.com") { return .google }
        if ids.contains("password") { return .email }
        return .apple
    }

    func signOut() {
        purchaseGeneration = UUID()
        do {
            GIDSignIn.sharedInstance.signOut()
            try Auth.auth().signOut()
        } catch {
            report(error, String(appLocalized: "Çıkış yapılamadı. Lütfen tekrar dene."))
        }
    }

    /// Apple requires in-app account deletion. Re-verifies the user (Firebase needs a recent
    /// sign-in), deletes the cloud data, revokes the Apple token when there is one, then deletes
    /// the account. Returns true when the account is gone.
    func deleteAccount(_ proof: Reauthentication, deleteData: () async throws -> Void) async -> Bool {
        purchaseGeneration = UUID()
        guard !isWorking else { return false }
        guard let user = Auth.auth().currentUser, user.uid == signedInUID else {
            errorMessage = String(appLocalized: "Oturum değişti. Hesabını kontrol edip tekrar dene.")
            return false
        }
        isWorking = true
        defer {
            deletingUID = nil
            isWorking = false
        }
        var appleAuthorizationCode: String?
        let credential: AuthCredential
        switch proof {
        case let .apple(result):
            guard let apple = appleCredential(from: result) else { return false }
            credential = apple.credential
            appleAuthorizationCode = apple.authorizationCode
        case let .password(password):
            guard let email = user.email, !password.isEmpty else {
                errorMessage = String(appLocalized: "Devam etmek için şifreni yaz.")
                return false
            }
            credential = EmailAuthProvider.credential(withEmail: email, password: password)
        case .google:
            guard let google = await googleCredential() else { return false }
            credential = google
        }
        do {
            try await user.reauthenticate(with: credential)
            guard user.uid == signedInUID, Auth.auth().currentUser?.uid == user.uid else {
                errorMessage = String(appLocalized: "Oturum değişti. Hesabını kontrol edip tekrar dene.")
                return false
            }
            deletingUID = user.uid
            try await deleteData()
            guard Auth.auth().currentUser?.uid == user.uid else {
                errorMessage = String(appLocalized: "Oturum değişti. Hesabını kontrol edip tekrar dene.")
                return false
            }
            if let code = appleAuthorizationCode, !code.isEmpty {
                try await Auth.auth().revokeToken(withAuthorizationCode: code)
            }
            guard Auth.auth().currentUser?.uid == user.uid else {
                errorMessage = String(appLocalized: "Oturum değişti. Hesabını kontrol edip tekrar dene.")
                return false
            }
            try await user.delete()
            if Auth.auth().currentUser == nil { GIDSignIn.sharedInstance.signOut() }
            return true
        } catch let error as HouseholdError {
            errorMessage = error.message
            return false
        } catch {
            let nsError = error as NSError
            let wrongPassword = nsError.domain == AuthErrorDomain
                && AuthErrorCode(rawValue: nsError.code).map { [.wrongPassword, .invalidCredential].contains($0) } == true
            report(error, wrongPassword ? String(appLocalized: "Şifre hatalı.") : String(appLocalized: "Hesap silinemedi. İnternet bağlantını kontrol edip tekrar dene."))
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
                report(error, String(appLocalized: "Apple ile giriş tamamlanamadı. Lütfen tekrar dene."))
            }
            return nil
        case let .success(authorization):
            guard let appleID = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = pendingNonce,
                  let tokenData = appleID.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                report(nil, String(appLocalized: "Apple ile giriş tamamlanamadı. Lütfen tekrar dene."))
                return nil
            }
            let code = appleID.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: nonce, fullName: appleID.fullName)
            return AppleCredential(credential: credential, authorizationCode: code)
        }
    }

    private func report(_ error: Error?, _ message: String) {
        let code = error.map { ($0 as NSError).code } ?? 0
        logger.error("Account operation failed (code \(code, privacy: .public))")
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
