import Foundation
import Network
import Observation
import os

/// Whether the device can currently reach the internet, for UI hints only ("Çevrimdışısın").
/// Never use it to block a request: NWPathMonitor can be wrong in both directions (captive
/// portals, VPNs), so network calls still run and handle their own errors.
///
/// UI tests: always online, unless the launch arguments contain "-simulateOffline".
@MainActor
@Observable
final class NetworkMonitor {
    /// `true` until the first path update arrives, so the app never flashes an offline banner on launch.
    private(set) var isOnline = true
    /// Cellular or personal hotspot: fine for AI calls, but worth knowing for large downloads.
    private(set) var isExpensive = false
    /// Low Data Mode is on.
    private(set) var isConstrained = false
    /// Bumped every time the connection comes back, so views can react with `.onChange`.
    private(set) var reconnectCount = 0

    @ObservationIgnored private var monitor: NWPathMonitor?
    @ObservationIgnored private let queue = DispatchQueue(label: "com.neyesem.app.network-monitor", qos: .utility)
    @ObservationIgnored private let isSimulated: Bool
    nonisolated private static let logger = Logger(subsystem: "com.neyesem.app", category: "Network")

    /// - Parameter arguments: launch arguments (injectable for tests).
    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        let isUITesting = arguments.contains("-uiTesting")
        let simulateOffline = arguments.contains("-simulateOffline")
        isSimulated = isUITesting || simulateOffline
        if simulateOffline {
            isOnline = false
        }
    }

    /// Starts watching the network path. Safe to call more than once.
    func start() {
        guard !isSimulated, monitor == nil else { return }
        let pathMonitor = NWPathMonitor()
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            let expensive = path.isExpensive
            let constrained = path.isConstrained
            Task { @MainActor [weak self] in
                self?.apply(online: online, expensive: expensive, constrained: constrained)
            }
        }
        pathMonitor.start(queue: queue)
        monitor = pathMonitor
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
    }

    private func apply(online: Bool, expensive: Bool, constrained: Bool) {
        if online != isOnline {
            Self.logger.info("Network \(online ? "online" : "offline", privacy: .public)")
            if online { reconnectCount += 1 }
            isOnline = online
        }
        if expensive != isExpensive { isExpensive = expensive }
        if constrained != isConstrained { isConstrained = constrained }
    }
}

// MARK: - Friendly offline messages

extension AIServiceError {
    /// Offline, a transient failure gets a calm "you're offline" text instead of a provider error.
    /// Account, quota and safety errors keep their own message: they are not caused by the network.
    func offlineAwareMessage(isOnline: Bool) -> String {
        guard !isOnline, case .unavailable = self else { return message }
        return OfflineCopy.ai
    }

    /// True when the failure is most likely just the missing connection.
    func isLikelyOffline(isOnline: Bool) -> Bool {
        guard !isOnline, case .unavailable = self else { return false }
        return true
    }
}

/// Turkish, casual copy shared by the offline banner and offline-aware error cards.
enum OfflineCopy {
    static let banner = String(appLocalized: "Çevrimdışısın — değişiklikler bağlanınca eşitlenecek")
    static let bannerShort = String(appLocalized: "Çevrimdışı")
    static let ai = String(appLocalized: "Şu an internet yok gibi görünüyor. Bağlanınca tekrar dene; dolabın ve tariflerin burada seni bekliyor.")
    static let barcode = String(appLocalized: "İnternet yok, ürünü sorgulayamadık. Adını elle yazabilirsin.")
    static let recipeImport = String(appLocalized: "İnternet yok, sayfayı açamadık. Bağlanınca bağlantıyı tekrar dene.")
    static let aiDisabledHint = String(appLocalized: "İnternete bağlanınca kullanabilirsin.")
}
