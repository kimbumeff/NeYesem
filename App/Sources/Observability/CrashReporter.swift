import FirebaseCrashlytics
import Foundation
import os

/// Thin, privacy-safe facade over Firebase Crashlytics.
///
/// - Breadcrumbs are compile-time strings only (`StaticString`), so no user text can leak.
/// - Non-fatal errors are recorded as `domain` + `code` only; messages/userInfo are dropped.
/// - No user id is ever set.
/// - Until `activate` runs (only when Firebase is configured, i.e. never in UI tests or
///   previews) every call is a no-op, so `CrashReporter.shared` is always safe to use.
///
/// Usage: `CrashReporter.shared.breadcrumb("store.sync.retry")`,
/// `CrashReporter.shared.record(domain: "ai.chef", code: 3)`.
final class CrashReporter: Sendable {
    static let shared = CrashReporter()

    private struct State {
        var isActive = false
        var isEnabled = false
    }

    static let maxDomainLength = 64
    private static let logger = Logger(subsystem: "com.neyesem.app", category: "CrashReporter")

    private let state = OSAllocatedUnfairLock(initialState: State())

    private init() {}

    /// Call once, right after `FirebaseApp.configure()`.
    func activate(collectionEnabled: Bool) {
        state.withLock { (current: inout State) in current.isActive = true }
        setCollectionEnabled(collectionEnabled)
    }

    /// Applies the user's consent. Enabling takes effect right away; disabling stops our own
    /// logging immediately and Crashlytics' automatic collection from the next launch
    /// (Crashlytics API limitation). Pending reports are deleted on opt-out.
    func setCollectionEnabled(_ enabled: Bool) {
        let isActive = state.withLock { (current: inout State) -> Bool in
            current.isEnabled = enabled
            return current.isActive
        }
        guard isActive else { return }
        let crashlytics = Crashlytics.crashlytics()
        crashlytics.setCrashlyticsCollectionEnabled(enabled)
        if !enabled {
            crashlytics.deleteUnsentReports()
        }
        Self.logger.info("Crash reporting \(enabled ? "enabled" : "disabled", privacy: .public)")
    }

    /// Adds a short, constant breadcrumb shown with the next crash report.
    func breadcrumb(_ message: StaticString) {
        guard isLive else { return }
        Crashlytics.crashlytics().log(message.description)
    }

    /// Records a non-fatal error by domain and code only, e.g. `record(domain: "ai.scan", code: 2)`.
    func record(domain: String, code: Int) {
        guard isLive else { return }
        let error = NSError(domain: Self.sanitizedDomain(domain), code: code, userInfo: nil)
        Crashlytics.crashlytics().record(error: error)
    }

    /// Convenience: records `error`'s numeric code under `domain`; its message is never sent.
    func record(_ error: Error, domain: String) {
        record(domain: domain, code: (error as NSError).code)
    }

    /// Breadcrumb for an analytics event name (already validated, no free text).
    func breadcrumb(event name: String) {
        guard isLive else { return }
        Crashlytics.crashlytics().log("event: \(name)")
    }

    private var isLive: Bool {
        state.withLock { $0.isActive && $0.isEnabled }
    }

    /// Keeps only `[a-z0-9._-]`, so a caller cannot smuggle free text into a domain.
    static func sanitizedDomain(_ domain: String) -> String {
        let allowed = domain.lowercased().filter { character in
            character.isASCII && (character.isLetter || character.isNumber || character == "." || character == "_" || character == "-")
        }
        let trimmed = String(allowed.prefix(maxDomainLength))
        return trimmed.isEmpty ? "app" : trimmed
    }
}
