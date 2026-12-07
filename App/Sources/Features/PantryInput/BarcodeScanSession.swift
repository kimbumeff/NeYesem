import Foundation
import NeYesemCore
import Observation

/// A barcode the database did not know (or could not be asked about); the user names it once.
struct UnknownBarcode: Identifiable, Equatable, Sendable {
    let code: String
    /// True when the lookup failed because we were offline.
    let wasOffline: Bool

    var id: String { code }
}

/// State of one barcode session: debounced scans, lookups in flight, unknown codes and the tray.
@MainActor
@Observable
final class BarcodeScanSession {
    /// The camera reports a code again while it stays in view; ignore repeats this long.
    static let repeatInterval: TimeInterval = 2.5

    private(set) var tray = PantryTray()
    private(set) var pendingCodes: [String] = []
    private(set) var unknown: UnknownBarcode?
    /// Name of the last product added, for the small confirmation toast.
    private(set) var lastAddedName: String?
    /// Bumped on every successful add / unknown code (drives haptics).
    private(set) var addTick = 0
    private(set) var warningTick = 0

    @ObservationIgnored private var lastSeen: [String: Date] = [:]
    @ObservationIgnored private var unknownQueue: [UnknownBarcode] = []
    @ObservationIgnored private let lookup: any BarcodeLookup
    @ObservationIgnored private let memory: BarcodeMemory
    @ObservationIgnored private let now: () -> Date

    init(lookup: any BarcodeLookup, memory: BarcodeMemory, now: @escaping () -> Date = { Date() }) {
        self.lookup = lookup
        self.memory = memory
        self.now = now
    }

    /// Production lookup, or the offline mock under `-uiTesting`.
    static func makeDefault() -> BarcodeScanSession {
        let lookup: any BarcodeLookup = PantryInputLaunchHooks.isUITesting ? MockBarcodeLookup() : OpenFoodFactsLookup()
        return BarcodeScanSession(lookup: lookup, memory: .shared)
    }

    // MARK: Scans

    /// Handles a code from the camera, the manual field or a test hook.
    /// - Returns: false when the text is not an EAN-8 / UPC-A / EAN-13 code.
    @discardableResult
    func handle(_ raw: String, force: Bool = false) -> Bool {
        guard let code = BarcodeProductMapper.normalizedCode(raw) else { return false }
        let date = now()
        if !force, let seen = lastSeen[code], date.timeIntervalSince(seen) < Self.repeatInterval {
            return true
        }
        lastSeen[code] = date
        if let remembered = memory.lookup(code) {
            add(remembered.match)
            return true
        }
        guard !pendingCodes.contains(code), unknown?.code != code,
              !unknownQueue.contains(where: { $0.code == code }) else { return true }
        pendingCodes = pendingCodes + [code]
        Task { await resolve(code) }
        return true
    }

    private func resolve(_ code: String) async {
        defer { pendingCodes = pendingCodes.filter { $0 != code } }
        do {
            if let product = try await lookup.product(for: code), let match = BarcodeProductMapper.match(product) {
                memory.remember(code: code, match: match, at: now())
                add(match)
            } else {
                askName(for: UnknownBarcode(code: code, wasOffline: false))
            }
        } catch {
            askName(for: UnknownBarcode(code: code, wasOffline: true))
        }
    }

    private func add(_ match: BarcodePantryMatch) {
        tray = tray.adding(PantryTrayItem(package: match))
        lastAddedName = match.displayName
        addTick += 1
    }

    // MARK: Unknown codes

    private func askName(for barcode: UnknownBarcode) {
        warningTick += 1
        if unknown == nil {
            unknown = barcode
        } else {
            unknownQueue = unknownQueue + [barcode]
        }
    }

    /// The user named an unknown package ("Nar ekşisi 500 ml"): remember it and add it.
    func name(_ barcode: UnknownBarcode, as text: String, quantity: Double?, unit: MeasureUnit) {
        let parsed = PackageQuantityParser.split(text)
        guard let name = BarcodeProductMapper.canonicalName(parsed.name, brands: nil) else {
            skipUnknown()
            return
        }
        let size: (Double, MeasureUnit)? = quantity.map { ($0, unit) }
            ?? parsed.quantity.map { ($0.quantity, $0.unit) }
        let match = BarcodePantryMatch(
            name: name,
            quantity: size?.0,
            unit: size?.1,
            category: CategoryGuesser.guess(name),
            brand: nil
        )
        memory.remember(code: barcode.code, match: match, at: now())
        add(match)
        showNextUnknown()
    }

    func skipUnknown() {
        showNextUnknown()
    }

    private func showNextUnknown() {
        guard let next = unknownQueue.first else {
            unknown = nil
            return
        }
        unknown = next
        unknownQueue = Array(unknownQueue.dropFirst())
    }

    // MARK: Tray

    func step(_ id: UUID, by steps: Double) {
        tray = tray.stepping(id, by: steps)
    }

    func remove(_ id: UUID) {
        tray = tray.removing(id)
    }

    func clearTray() {
        tray = PantryTray()
    }

    func clearToast() {
        lastAddedName = nil
    }
}
