import Foundation
#if os(iOS)
import StoreKit
import SwiftUI
#endif

// Cloud linking is opt-in and gated independently of local StoreKit purchases. Never infer account ownership from the current device or a restored receipt.
// The session generation must be replaced on every sign-out, including A -> guest -> A.
@MainActor
enum PurchaseLink {
    enum Environment: String, Codable, Sendable { case sandbox = "Sandbox", production = "Production" }
    struct Session: Equatable {
        let uid: String
        let generation: UUID
        let environment: Environment
    }
    struct ServerReply: Decodable, Sendable {
        let uid: String
        let environment: Environment
        let token: String
    }
    struct Binding {
        let session: Session
        let token: UUID
        fileprivate init(session: Session, token: UUID) {
            self.session = session
            self.token = token
        }
    }
    enum Failure: Error { case unavailable }

    // Only for a new purchase explicitly targeting a signed-in account.
    // No catch-and-retry as guest. Restore must never issue a new binding.
    static func prepare(session: Session, current: () -> Session?,
                        reserve: () async throws -> ServerReply) async throws -> Binding {
        guard !Task.isCancelled, current() == session, !session.uid.isEmpty,
              session.uid.count <= 128, !session.uid.contains("/"),
              ![".", ".."].contains(session.uid) else { throw Failure.unavailable }
        let reply = try await reserve()
        guard !Task.isCancelled, current() == session, reply.uid == session.uid,
              reply.environment == session.environment, let id = UUID(uuidString: reply.token),
              id.uuid.6 >> 4 == 4, id.uuid.8 >> 6 == 2 else { throw Failure.unavailable }
        return Binding(session: session, token: id)
    }

    static func check(_ binding: Binding, current: Session?) throws -> UUID {
        guard !Task.isCancelled, current == binding.session else { throw Failure.unavailable }
        return binding.token
    }

    // A match permits submitting proof only. It never grants an entitlement.
    static func permitsProof(_ binding: Binding, current: Session?, token: UUID?,
                             environment: Environment, directlyPurchased: Bool) -> Bool {
        guard directlyPurchased, environment == binding.session.environment,
              let id = try? check(binding, current: current) else { return false }
        return token == id
    }

    #if os(iOS)
    static func checkout(product: Product, action: PurchaseAction, binding: Binding,
                         current: () -> Session?) async throws -> Product.PurchaseResult {
        let id = try check(binding, current: current())
        return try await action(product, options: [.appAccountToken(id)])
    }

    // For restore, use only an already established server binding for this account.
    static func proof(_ result: VerificationResult<StoreKit.Transaction>, binding: Binding,
                      current: Session?, allowedProducts: Set<String>) -> String? {
        guard case .verified(let tx) = result, allowedProducts.contains(tx.productID),
              tx.productType == .autoRenewable else { return nil }
        let env: Environment
        switch tx.environment {
        case .production: env = .production
        case .sandbox: env = .sandbox
        default: return nil
        }
        guard permitsProof(binding, current: current, token: tx.appAccountToken,
                           environment: env, directlyPurchased: tx.ownershipType == .purchased) else { return nil }
        return result.jwsRepresentation
    }
    #endif
}

#if os(iOS)
import FirebaseAuth
import FirebaseCore
import FirebaseFunctions

extension AccountService {
    /// No remote switch can enable this on production, on TestFlight, or outside a QA simulator.
    var purchaseSession: PurchaseLink.Session? {
        #if DEBUG && targetEnvironment(simulator)
        guard ProcessInfo.processInfo.arguments.contains("-qaPurchaseLink"),
              FirebaseApp.app()?.options.projectID == "demo-neyesem-qa",
              !isWorking, deletingUID == nil, let uid = signedInUID,
              let user = Auth.auth().currentUser, user.uid == uid,
              !user.isAnonymous, user.isEmailVerified else { return nil }
        return .init(uid: uid, generation: purchaseGeneration, environment: .sandbox)
        #else
        return nil
        #endif
    }
}

extension PurchaseLink {
    private struct Request: Encodable, Sendable {
        let expectedUID: String
        let environment: Environment
        let operation: String
        let explicitLink: Bool
        let signedTransaction: String?
    }
    private struct Reply: Decodable, Sendable {
        let binding: ServerReply?
        let active: Bool?
    }
    private static func call(_ operation: String, session: Session, account: AccountService,
                             proof: String? = nil) async throws -> Reply {
        #if DEBUG && targetEnvironment(simulator)
        guard account.purchaseSession == session, !Task.isCancelled else { throw Failure.unavailable }
        let functions = Functions.functions()
        functions.useEmulator(withHost: "127.0.0.1", port: 15109)
        let invoke = functions.httpsCallable("premiumBinding", requestAs: Request.self, responseAs: Reply.self)
        let response = try await invoke(Request(expectedUID: session.uid, environment: session.environment,
                                                operation: operation, explicitLink: operation == "prepare",
                                                signedTransaction: proof))
        guard account.purchaseSession == session, !Task.isCancelled else { throw Failure.unavailable }
        return response
        #else
        throw Failure.unavailable
        #endif
    }

    static func begin(_ session: Session, account: AccountService) async throws -> Binding {
        do {
            return try await prepare(session: session, current: { account.purchaseSession }) {
                guard let reply = try await call("prepare", session: session, account: account).binding
                    else { throw Failure.unavailable }
                return reply
            }
        } catch { throw Failure.unavailable }
    }

    /// Look up only existing links. Local entitlement delivery and finishing transactions
    /// remain entirely in SubscriptionStore, including when this service is offline.
    static func recover(_ session: Session, account: AccountService) async -> Bool {
        do {
            let existing = try await prepare(session: session, current: { account.purchaseSession }) {
                guard let reply = try await call("recover", session: session, account: account).binding
                    else { throw Failure.unavailable }
                return reply
            }
            for await result in StoreKit.Transaction.currentEntitlements {
                guard account.purchaseSession == session, !Task.isCancelled else { return false }
                if let signed = proof(result, binding: existing, current: account.purchaseSession,
                                      allowedProducts: Set(PremiumConfig.productIDs)) {
                    let reply = try await call("sync", session: session, account: account, proof: signed)
                    return reply.active == true
                }
            }
        } catch { return false }
        return false
    }
}
#endif
