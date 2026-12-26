import Foundation
import NeYesemCore
import Observation
import os
import WatchConnectivity

/// iPhone side of the Apple Watch companion.
///
/// - Follows `KitchenStore.shopping` and sends a compact snapshot (aisle-grouped on the phone with
///   NeYesemCore's `AisleOrder`) via `updateApplicationContext` whenever it changes.
/// - Cooking mode can publish its running step timers with `publishCookingTimers(_:recipeTitle:)`.
/// - Check-offs made on the watch arrive as `WatchCheckRequest`s and are applied to the store.
///
/// Disabled in UI tests and on devices without WatchConnectivity (iPad): every call is then a no-op.
@MainActor
@Observable
final class WatchSyncService {
    /// True once a paired watch has the companion app installed.
    private(set) var isWatchAppInstalled = false

    /// Applies a watch check-off. `start(store:)` points it at the store; replaceable for tests.
    @ObservationIgnored var onCheckRequest: ((WatchCheckRequest) -> Void)?

    private let session: WCSession?
    @ObservationIgnored private var relay: PhoneWatchSessionRelay?
    @ObservationIgnored private var isActivated = false
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var shopping: [WatchShoppingItem] = []
    @ObservationIgnored private var timers: [WatchTimerInfo] = []
    @ObservationIgnored private var lastSent: WatchSnapshot?
    private let logger = Logger(subsystem: "com.neyesem.app", category: "WatchSync")

    init(isEnabled: Bool = !ProcessInfo.processInfo.arguments.contains("-uiTesting")) {
        session = isEnabled && WCSession.isSupported() ? WCSession.default : nil
    }

    // MARK: Lifecycle

    /// Activates the session and starts mirroring the store's shopping list. Call once at launch
    /// (from `AppServices.init`) so a check-off queued on the watch is applied even when iOS
    /// wakes the app in the background to deliver it.
    func start(store: KitchenStore) {
        guard let session, !isStarted else { return }
        isStarted = true
        if onCheckRequest == nil {
            onCheckRequest = { [weak store] request in
                guard let store else { return }
                Self.apply(request, to: store)
            }
        }
        followShopping(of: store)

        let relay = PhoneWatchSessionRelay(
            onState: { [weak self] state in
                guard let self else { return }
                Task { @MainActor in self.sessionStateChanged(state) }
            },
            onCheck: { [weak self] request in
                guard let self else { return }
                Task { @MainActor in self.onCheckRequest?(request) }
            }
        )
        self.relay = relay
        session.delegate = relay
        session.activate()
    }

    /// Sets an item to the state the watch asked for. Idempotent: a repeated request is ignored.
    static func apply(_ request: WatchCheckRequest, to store: KitchenStore) {
        guard let item = store.shopping.first(where: { $0.id == request.itemID }) else { return }
        guard item.isChecked != request.isChecked else { return }
        store.toggleShopping(item)
    }

    // MARK: Publishing

    /// Replaces the shopping part of the snapshot and sends it if anything changed.
    func publishShopping(_ items: [ShoppingItem]) {
        shopping = Self.watchItems(from: items)
        push()
    }

    /// Mirrors cooking mode's step timers on the watch. Pass an empty array when cooking ends.
    func publishCookingTimers(_ cookingTimers: [CookingTimer], recipeTitle: String) {
        timers = cookingTimers.map { timer in
            WatchTimerInfo(
                id: "cook-\(timer.id)",
                title: "\(recipeTitle) · \(timer.title)",
                total: timer.total,
                endDate: timer.isRunning ? timer.endDate : nil,
                pausedRemaining: timer.isFinished ? 0 : timer.pausedRemaining,
                isFinished: timer.isFinished
            )
        }
        push()
    }

    /// Unchecked items first, capped so the context stays small; each tagged with its aisle.
    static func watchItems(from items: [ShoppingItem]) -> [WatchShoppingItem] {
        let ordered = items.filter { !$0.isChecked } + items.filter(\.isChecked)
        return ordered.prefix(WatchMessageCodec.maxShoppingItems).map { item in
            let aisle = AisleOrder.aisle(forName: item.displayName)
            return WatchShoppingItem(
                id: item.id,
                name: IngredientNames.displayStored(item.displayName),
                amount: item.quantityText,
                aisleRank: aisle.rawValue,
                aisleTitle: aisle.title.localizedKey,
                isChecked: item.isChecked
            )
        }
    }

    // MARK: Private

    /// Re-reads `store.shopping` after every change (Observation fires once per registration).
    @ObservationIgnored private weak var followedStore: KitchenStore?

    func replaceStore(_ store: KitchenStore) {
        guard isStarted else { return }
        timers = []
        onCheckRequest = { [weak store] request in
            if let store { Self.apply(request, to: store) }
        }
        followShopping(of: store)
    }

    private func followShopping(of store: KitchenStore) {
        followedStore = store
        let items = withObservationTracking {
            store.shopping
        } onChange: { [weak self, weak store] in
            Task { @MainActor [weak self, weak store] in
                guard let self, let store, self.followedStore === store else { return }
                self.followShopping(of: store)
            }
        }
        publishShopping(items)
    }

    private func sessionStateChanged(_ state: PhoneWatchSessionRelay.State) {
        isActivated = state.isActivated
        isWatchAppInstalled = state.isActivated && state.isPaired && state.isWatchAppInstalled
        if !isWatchAppInstalled {
            // A newly installed or replaced watch must get the full context again.
            lastSent = nil
        }
        push()
    }

    private func push() {
        guard let session, isActivated, isWatchAppInstalled else { return }
        let snapshot = WatchSnapshot(
            version: WatchSnapshot.currentVersion,
            sentAt: Date(),
            shopping: shopping,
            timers: timers
        )
        if let lastSent, lastSent.hasSameContent(as: snapshot) { return }
        guard let payload = WatchMessageCodec.payload(for: snapshot) else {
            logger.error("Watch snapshot could not be encoded")
            return
        }
        do {
            try session.updateApplicationContext(payload)
            lastSent = snapshot
        } catch {
            logger.error("Watch context update failed: \(String(describing: error), privacy: .private)")
        }
    }
}

/// WatchConnectivity calls its delegate on a background queue; this relay decodes there and hands
/// only Sendable values to the main-actor service.
final class PhoneWatchSessionRelay: NSObject, WCSessionDelegate, @unchecked Sendable {
    struct State: Sendable {
        let isActivated: Bool
        let isPaired: Bool
        let isWatchAppInstalled: Bool
    }

    private let onState: @Sendable (State) -> Void
    private let onCheck: @Sendable (WatchCheckRequest) -> Void
    private let logger = Logger(subsystem: "com.neyesem.app", category: "WatchSync")

    init(
        onState: @escaping @Sendable (State) -> Void,
        onCheck: @escaping @Sendable (WatchCheckRequest) -> Void
    ) {
        self.onState = onState
        self.onCheck = onCheck
        super.init()
    }

    private func report(_ session: WCSession) {
        let activated = session.activationState == .activated
        onState(State(
            isActivated: activated,
            isPaired: activated && session.isPaired,
            isWatchAppInstalled: activated && session.isWatchAppInstalled
        ))
    }

    private func receive(_ dictionary: [String: Any]) {
        guard let request = WatchMessageCodec.checkRequest(from: dictionary) else {
            logger.error("Ignored an unknown watch message")
            return
        }
        onCheck(request)
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            logger.error("Watch session activation failed: \(String(describing: error), privacy: .private)")
        }
        report(session)
    }

    func sessionDidBecomeInactive(_ session: WCSession) {
        report(session)
    }

    func sessionDidDeactivate(_ session: WCSession) {
        // The user switched to another watch: activate again for the new one.
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        report(session)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        receive(userInfo)
    }
}
