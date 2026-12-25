import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import NeYesemCore
import os

/// Server-side monthly AI usage counter, enforced by Firestore rules (no Cloud Functions on Spark):
///   users/{uid}/usage/{yyyy-MM}        { <AIFeature.rawValue>: Int, updatedAt }   month in UTC
///   users/{uid}/entitlements/current   { premiumUntil, productId?, updatedAt }
///
/// Each reservation is one transaction that bumps one feature by exactly 1; the rules reject it
/// past the limit, so reinstalling the app no longer resets the free allowance.
/// What it does NOT protect against: a modified client can call Gemini without reserving (Firebase
/// AI Logic does not consult Firestore), and the premium marker is self-declared because there is
/// no server to verify StoreKit receipts. App Check + AI Logic per-user rate limits stay the hard
/// guard for the Gemini quota.
@MainActor
final class UsageCloudCounter {
    /// The answer of one reservation.
    enum Outcome: Equatable, Sendable {
        /// Counted on the server; `used` includes this use.
        case reserved(used: Int)
        /// The server refused: the count is at the limit (`used`), or the rules rejected the write
        /// (`used == nil`, e.g. a device clock in another month).
        case limitReached(used: Int?)
    }

    /// The server could not decide (offline, signed out, rules not deployed, timeout): use the local quota.
    struct Unavailable: Error, Sendable {}

    /// Premium the app believes in, sent with the reservation so the rules apply the premium cap.
    struct PremiumClaim: Equatable, Sendable {
        let until: Date
        let productID: String?
    }

    /// The UI never waits longer than this for the server.
    nonisolated static let timeout: Duration = .seconds(3)
    /// The rules accept a marker at most 32 days ahead; stay below it to absorb clock skew.
    nonisolated private static let maxMarkerLead: TimeInterval = 30 * 24 * 60 * 60
    /// Refresh the marker when the stored one ends noticeably earlier than the claim.
    nonisolated private static let markerRefreshSlack: TimeInterval = 24 * 60 * 60
    nonisolated private static let readFailedDomain = "com.neyesem.usage.readFailed"
    nonisolated private static let logger = Logger(subsystem: "com.neyesem.app", category: "UsageCloud")

    private let db: Firestore
    private let currentUID: () -> String?
    private let now: () -> Date

    init(db: Firestore, currentUID: @escaping () -> String?, now: @escaping () -> Date = { Date() }) {
        self.db = db
        self.currentUID = currentUID
        self.now = now
    }

    /// `nil` under `-uiTesting` or when Firebase is not configured, so tests never touch Firestore.
    static func makeIfAvailable() -> UsageCloudCounter? {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTesting"), FirebaseApp.app() != nil else { return nil }
        return UsageCloudCounter(db: Firestore.firestore(), currentUID: { Auth.auth().currentUser?.uid })
    }

    var isSignedIn: Bool { currentUID() != nil }

    /// Reserves one use of `feature`: `true` when counted, `false` when the monthly limit is reached.
    /// Throws `Unavailable` when the server cannot answer within `timeout`; callers fall back to the
    /// local quota.
    func reserve(_ feature: AIFeature) async throws -> Bool {
        switch try await reserve(feature, limit: UsageLimits.standard.limit(for: feature, tier: .free), premium: nil) {
        case .reserved: return true
        case .limitReached: return false
        }
    }

    /// Full form used by `UsageTracker`: the limit for the user's tier and, for premium, the claim.
    func reserve(_ feature: AIFeature, limit: Int, premium: PremiumClaim?) async throws -> Outcome {
        guard let uid = currentUID() else { throw Unavailable() }
        let request = Request(
            usage: db.collection("users").document(uid).collection("usage").document(Self.periodID(for: now())),
            entitlement: db.collection("users").document(uid).collection("entitlements").document("current"),
            field: feature.rawValue,
            limit: limit,
            marker: premium.flatMap { markerData($0) }
        )
        let db = self.db
        do {
            return try await Self.withTimeout { try await Self.runReservation(request, in: db) }
        } catch let error as Unavailable {
            throw error
        } catch {
            Self.logger.error("Reserve \(feature.rawValue, privacy: .public) failed: \(String(describing: error), privacy: .private)")
            throw Unavailable()
        }
    }

    /// "yyyy-MM" in UTC, matching the rules' month derived from `request.time`.
    static func periodID(for date: Date) -> String {
        let period = UsagePeriod(containing: date, calendar: UsageQuota.calendar(timeZone: TimeZone(identifier: "UTC") ?? .gmt))
        return String(format: "%04d-%02d", period.year, period.month)
    }

    // MARK: Transaction

    private struct Request: @unchecked Sendable {
        let usage: DocumentReference
        let entitlement: DocumentReference
        let field: String
        let limit: Int
        /// Marker to write when the stored one is missing or older than the claim.
        let marker: Marker?
    }

    private struct Marker: Sendable {
        let premiumUntil: Date
        let productID: String?
    }

    private func markerData(_ claim: PremiumClaim) -> Marker? {
        let until = min(claim.until, now().addingTimeInterval(Self.maxMarkerLead))
        guard until > now().addingTimeInterval(60) else { return nil }
        return Marker(premiumUntil: until, productID: claim.productID.flatMap { $0.isEmpty ? nil : String($0.prefix(200)) })
    }

    /// Nonisolated so the transaction closures are not main-actor closures: Firestore runs the
    /// update block on its own queue.
    nonisolated private static func runReservation(_ request: Request, in db: Firestore) async throws -> Outcome {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Outcome, Error>) in
            db.runTransaction({ transaction, errorPointer -> Any? in
                UsageCloudCounter.reservationBody(request, transaction: transaction, errorPointer: errorPointer)
            }, completion: { value, error in
                if let error {
                    continuation.resume(throwing: UsageCloudCounter.classify(error))
                } else if let result = value as? [String: Int], let used = result["used"], let reserved = result["reserved"] {
                    continuation.resume(returning: reserved == 1 ? .reserved(used: used) : .limitReached(used: used))
                } else {
                    continuation.resume(throwing: Unavailable())
                }
            })
        }
    }

    /// Runs inside the Firestore transaction (possibly more than once on contention).
    nonisolated private static func reservationBody(
        _ request: Request,
        transaction: Transaction,
        errorPointer: NSErrorPointer
    ) -> Any? {
        let usage: DocumentSnapshot
        var entitlement: DocumentSnapshot?
        do {
            usage = try transaction.getDocument(request.usage)
            if request.marker != nil {
                entitlement = try transaction.getDocument(request.entitlement)
            }
        } catch {
            // A denied read means the rules are not deployed (or the account is gone): not a quota answer.
            errorPointer?.pointee = NSError(domain: UsageCloudCounter.readFailedDomain, code: 1, userInfo: [NSUnderlyingErrorKey: error])
            return nil
        }
        let used = max(0, (usage.data()?[request.field] as? NSNumber)?.intValue ?? 0)
        guard used < request.limit else {
            return ["used": used, "reserved": 0]
        }
        if let marker = request.marker, needsMarker(marker, stored: entitlement) {
            var data: [String: Any] = [
                "premiumUntil": Timestamp(date: marker.premiumUntil),
                "updatedAt": FieldValue.serverTimestamp()
            ]
            if let productID = marker.productID {
                data["productId"] = productID
            }
            transaction.setData(data, forDocument: request.entitlement)
        }
        transaction.setData(
            [request.field: used + 1, "updatedAt": FieldValue.serverTimestamp()],
            forDocument: request.usage,
            merge: true
        )
        return ["used": used + 1, "reserved": 1]
    }

    nonisolated private static func needsMarker(_ marker: Marker, stored: DocumentSnapshot?) -> Bool {
        guard let until = (stored?.data()?["premiumUntil"] as? Timestamp)?.dateValue() else { return true }
        return until < marker.premiumUntil.addingTimeInterval(-markerRefreshSlack)
    }

    /// Every failure is "can't tell" and falls back to the device quota. The body already answers
    /// "limit reached" from the count it read, so a rejected write is not the limit: it is a rules,
    /// App Check or clock mismatch, and treating it as the limit locked paying users out for a month.
    nonisolated private static func classify(_ error: Error) -> Error {
        let nsError = error as NSError
        logger.error("Usage transaction failed: \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        return Unavailable()
    }

    // MARK: Timeout

    /// Races the reservation against `timeout`. A late transaction may still land on the server;
    /// that use is then counted without being granted, which errs on the safe side.
    /// Not a task group: a group waits for every child, so a Firestore transaction that ignores
    /// cancellation kept the UI waiting far past `timeout`. Whichever side finishes first resumes.
    nonisolated private static func withTimeout(
        _ operation: @escaping @Sendable () async throws -> Outcome
    ) async throws -> Outcome {
        let gate = ResumeOnce<Outcome>()
        return try await withCheckedThrowingContinuation { continuation in
            gate.install(continuation)
            let work = Task {
                do {
                    gate.resume(with: .success(try await operation()))
                } catch {
                    gate.resume(with: .failure(error))
                }
            }
            Task {
                try? await Task.sleep(for: UsageCloudCounter.timeout)
                gate.resume(with: .failure(Unavailable()))
                work.cancel()
            }
        }
    }
}

/// Resumes a checked continuation exactly once, from whichever task gets there first.
private final class ResumeOnce<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?

    func install(_ continuation: CheckedContinuation<Value, Error>) {
        lock.lock()
        self.continuation = continuation
        lock.unlock()
    }

    func resume(with result: Result<Value, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}
