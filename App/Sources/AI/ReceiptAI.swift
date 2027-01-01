import Foundation
import NeYesemCore

/// Reads grocery receipt photos into pantry candidates (AIFeature.receiptScan). Results always go
/// through `ScanReviewView` before anything is written.
@MainActor
protocol ReceiptAI: AnyObject {
    /// `images` are JPEG data, already downscaled by the caller (max 1600 px, quality ~0.7).
    func scanReceipt(images: [Data]) async throws -> [ScannedItem]
}

extension AIClient {
    func scanReceipt(images: [Data]) async throws(AIServiceError) -> [ScannedItem] {
        let key = visionKey(.receiptScan, images)
        if case let .items(items)? = previousVision(key) { return items }
        let access = try await checkAccess(.receiptScan)
        guard let receiptService = service as? ReceiptAI else { throw .notConfigured }
        let items: [ScannedItem]
        do {
            items = try await receiptService.scanReceipt(images: images)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        guard !items.isEmpty else { throw .nothingFound }
        rememberVision(.items(items), key: key)
        gate.recordUse(.receiptScan)
        return items
    }
}

/// Prompt for Turkish supermarket receipts. Same item shape as the photo scan so
/// `AIResponseParser.parseScan` (validation, clamping, duplicate merge) is reused.
enum ReceiptPrompts {
    static func request(imageCount: Int) -> String {
        imageCount == 1
            ? "Bu market fişindeki gıda ürünlerini listele."
            : "Bu \(imageCount) fotoğraf aynı market fişinin parçaları. Gıda ürünlerini bir kez listele."
    }
}

// MARK: - Mock

/// Deterministic receipt for UI tests: Domates 0,856 kg, Süt 2 L, Makarna 500 g, Ekmek (doubtful).
extension MockAIService: ReceiptAI {
    func scanReceipt(images: [Data]) async throws -> [ScannedItem] {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        return [
            ScannedItem(
                normalizedName: "domates", displayName: "Domates", quantity: 0.856, unit: .kilogram,
                brand: nil, category: .sebzeMeyve, confidence: 0.92
            ),
            ScannedItem(
                normalizedName: "süt", displayName: "Süt", quantity: 2, unit: .litre,
                brand: nil, category: .sutUrunleri, confidence: 0.9
            ),
            ScannedItem(
                normalizedName: "makarna", displayName: "Makarna", quantity: 500, unit: .gram,
                brand: nil, category: .kuruGida, confidence: 0.88
            ),
            ScannedItem(
                normalizedName: "ekmek", displayName: "Ekmek", quantity: nil, unit: nil,
                brand: nil, category: .firin, confidence: 0.5
            )
        ]
    }
}
