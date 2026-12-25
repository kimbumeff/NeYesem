import Foundation
import NeYesemCore
import Observation
import os

private let barcodeLogger = Logger(subsystem: "com.neyesem.app", category: "Barcode")

// MARK: - Lookup

enum BarcodeLookupError: Error, Equatable {
    /// Network down, timeout or server error: the product may exist, we just could not ask.
    case unreachable
}

/// Finds product data for a barcode. `nil` = the database does not know it.
protocol BarcodeLookup: Sendable {
    func product(for code: String) async throws(BarcodeLookupError) -> BarcodeProduct?
}

/// Open Food Facts public API. Sends only the barcode and a generic User-Agent — no user data.
struct OpenFoodFactsLookup: BarcodeLookup {
    static let fields = "product_name,product_name_tr,brands,quantity,categories_tags"
    static let userAgent = "NeYesem/1.0 (iOS)"
    static let timeout: TimeInterval = 8

    func product(for code: String) async throws(BarcodeLookupError) -> BarcodeProduct? {
        // Only digit codes reach the URL (no path tricks).
        guard let clean = BarcodeProductMapper.normalizedCode(code),
              var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(clean).json") else {
            return nil
        }
        components.queryItems = [URLQueryItem(name: "fields", value: Self.fields)]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: Self.timeout)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch {
            barcodeLogger.error("Lookup failed: \(String(describing: error), privacy: .private)")
            throw .unreachable
        }
        let (data, response) = result
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // 404 carries {"status":0,"status_verbose":"product not found"}: an answer, not an outage.
        if status == 404 { return nil }
        guard (200..<300).contains(status) else {
            barcodeLogger.error("Lookup HTTP \(status, privacy: .public)")
            throw .unreachable
        }
        return BarcodeProductMapper.decodeOpenFoodFacts(data, code: clean)
    }
}

/// UI tests: no network. Knows one milk carton; every other code is unknown.
struct MockBarcodeLookup: BarcodeLookup {
    static let milkCodes: Set<String> = ["8690504000006", "8690504000000"]

    func product(for code: String) async throws(BarcodeLookupError) -> BarcodeProduct? {
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard Self.milkCodes.contains(code) else { return nil }
        return BarcodeProduct(
            code: code, name: "Pınar Süt 1L", turkishName: nil, brands: "Pınar",
            quantity: "1 l", categoryTags: ["en:dairies", "en:milks"]
        )
    }
}

// MARK: - Memory

/// What the user (or the database) told us a barcode is; makes the next scan instant and offline.
struct RememberedBarcode: Codable, Hashable, Sendable {
    let code: String
    let name: String
    let quantity: Double?
    let unit: MeasureUnit?
    let category: FoodCategory
    let updatedAt: Date

    var match: BarcodePantryMatch {
        BarcodePantryMatch(name: name, quantity: quantity, unit: unit, category: category, brand: nil)
    }
}

/// Barcode → product memory, kept on device as JSON in Application Support (in memory under
/// `-uiTesting`). Use `BarcodeMemory.shared`.
@MainActor
@Observable
final class BarcodeMemory {
    static let maxEntries = 1000
    static let shared = BarcodeMemory.makeDefault()

    private(set) var entries: [String: RememberedBarcode] = [:]
    @ObservationIgnored private let fileURL: URL?

    init(fileURL: URL?) {
        self.fileURL = fileURL
        entries = Self.load(from: fileURL)
    }

    static func makeDefault() -> BarcodeMemory {
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            return BarcodeMemory(fileURL: nil)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return BarcodeMemory(fileURL: base.appendingPathComponent("barcode-memory.json"))
    }

    func lookup(_ code: String) -> RememberedBarcode? {
        entries[code]
    }

    func remember(code: String, match: BarcodePantryMatch, at date: Date = Date()) {
        let entry = RememberedBarcode(
            code: code, name: match.name, quantity: match.quantity, unit: match.unit,
            category: match.category, updatedAt: date
        )
        var next = entries
        next[code] = entry
        if next.count > Self.maxEntries {
            let oldest = next.values.sorted { $0.updatedAt < $1.updatedAt }.prefix(next.count - Self.maxEntries)
            oldest.forEach { next[$0.code] = nil }
        }
        entries = next
        save()
    }

    private func save() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder.kitchen.encode(Array(entries.values))
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            barcodeLogger.error("Saving barcode memory failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    private static func load(from fileURL: URL?) -> [String: RememberedBarcode] {
        guard let fileURL, FileManager.default.fileExists(atPath: fileURL.path) else { return [:] }
        do {
            let data = try Data(contentsOf: fileURL)
            let list = try JSONDecoder.kitchen.decode([RememberedBarcode].self, from: data)
            return Dictionary(list.map { ($0.code, $0) }, uniquingKeysWith: { lhs, rhs in lhs.updatedAt > rhs.updatedAt ? lhs : rhs })
        } catch {
            barcodeLogger.error("Loading barcode memory failed: \(error.localizedDescription, privacy: .private)")
            return [:]
        }
    }
}
