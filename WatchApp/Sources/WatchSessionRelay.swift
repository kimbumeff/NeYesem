import Foundation
import os
import WatchConnectivity

/// Watch side of WatchConnectivity. Delegate calls arrive on a background queue; the relay decodes
/// them there and hands only Sendable values to `WatchKitchenModel` on the main actor.
final class WatchSessionRelay: NSObject, WCSessionDelegate, @unchecked Sendable {
    struct State: Sendable {
        let isActivated: Bool
        let isReachable: Bool
    }

    private let onSnapshot: @Sendable (WatchSnapshot) -> Void
    private let onState: @Sendable (State) -> Void
    private static let logger = Logger(subsystem: "com.neyesem.app.watchkitapp", category: "WatchSync")

    init(
        onSnapshot: @escaping @Sendable (WatchSnapshot) -> Void,
        onState: @escaping @Sendable (State) -> Void
    ) {
        self.onSnapshot = onSnapshot
        self.onState = onState
        super.init()
    }

    func activate() {
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    /// Phone open and reachable: instant message; otherwise (or if that fails) a queued transfer
    /// that WatchConnectivity delivers later, even to a suspended phone app.
    func send(_ request: WatchCheckRequest) {
        let session = WCSession.default
        guard session.activationState == .activated,
              let payload = WatchMessageCodec.payload(for: request) else { return }
        guard session.isReachable else {
            Self.queue(request)
            return
        }
        session.sendMessage(payload, replyHandler: nil) { error in
            Self.logger.error("Watch message failed, queueing: \(String(describing: error), privacy: .public)")
            Self.queue(request)
        }
    }

    private static func queue(_ request: WatchCheckRequest) {
        guard let payload = WatchMessageCodec.payload(for: request) else { return }
        _ = WCSession.default.transferUserInfo(payload)
    }

    private func report(_ session: WCSession) {
        let activated = session.activationState == .activated
        onState(State(isActivated: activated, isReachable: activated && session.isReachable))
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            Self.logger.error("Watch session activation failed: \(String(describing: error), privacy: .public)")
        }
        // The latest context survives relaunches; show it right away.
        if let snapshot = WatchMessageCodec.snapshot(from: session.receivedApplicationContext) {
            onSnapshot(snapshot)
        }
        report(session)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let snapshot = WatchMessageCodec.snapshot(from: applicationContext) else {
            Self.logger.error("Ignored an unreadable phone snapshot")
            return
        }
        onSnapshot(snapshot)
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        report(session)
    }
}
