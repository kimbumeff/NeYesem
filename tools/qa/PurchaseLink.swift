import Foundation
#if os(iOS)
import StoreKit
import SwiftUI
#endif

// Test-only contract. Never infer account ownership from the current device or a restored receipt.
// The session generation must be replaced on every sign-out, including A -> guest -> A.
@MainActor
enum PurchaseLink {
    enum Environment { case sandbox, production }
    struct Session: Equatable {
        let uid: String
        let generation: UUID
        let environment: Environment
    }
    struct ServerReply {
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
