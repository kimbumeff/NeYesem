import FirebaseAILogic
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
        try await checkAccess(.receiptScan)
        guard let receiptService = service as? ReceiptAI else { throw .notConfigured }
        let items: [ScannedItem]
        do {
            items = try await receiptService.scanReceipt(images: images)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        gate.recordUse(.receiptScan)
        guard !items.isEmpty else { throw .nothingFound }
        return items
    }
}

// MARK: - Gemini

extension GeminiAIService: ReceiptAI {
    func scanReceipt(images: [Data]) async throws -> [ScannedItem] {
        let photos = Array(images.prefix(ImageCompressor.maxImages))
        guard !photos.isEmpty else { throw AIServiceError.nothingFound }

        var parts: [any Part] = photos.map { InlineDataPart(data: $0, mimeType: "image/jpeg") }
        parts.append(TextPart(ReceiptPrompts.request(imageCount: photos.count)))
        let model = ai.generativeModel(
            modelName: config.visionModel,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: ReceiptPrompts.schema),
            systemInstruction: ModelContent(role: "system", parts: ReceiptPrompts.instruction),
            requestOptions: RequestOptions(timeout: Self.requestTimeout)
        )

        let text = try await generate(model: model, content: [ModelContent(role: "user", parts: parts)], feature: .receiptScan)
        do {
            let items = try AIResponseParser.parseScan(text)
            logger.info("Receipt parsed \(items.count, privacy: .public) items from \(photos.count, privacy: .public) images")
            return items
        } catch {
            logger.error("Receipt answer unusable: \(String(describing: error), privacy: .public)")
            throw AIServiceError.nothingFound
        }
    }
}

/// Prompt and schema for Turkish supermarket receipts. Same item shape as the photo scan so
/// `AIResponseParser.parseScan` (validation, clamping, duplicate merge) is reused.
enum ReceiptPrompts {
    static let instruction = """
    You read photos of Turkish grocery receipts (Migros, A101, BİM, ŞOK, CarrefourSA, Macrofood, \
    local markets) for a food inventory app. Return strict JSON matching the schema: one entry per \
    FOOD or DRINK product line. Never invent products, amounts or brands.
    Skip every line that is not food: totals (TOPLAM, ARA TOPLAM, KDV, TOPKDV), payment (NAKİT, \
    KREDİ KARTI, PARA ÜSTÜ), discounts (İNDİRİM, KAMPANYA, MONEY, PUAN), carrier bags (POŞET, \
    TAŞIMA POŞETİ), deposits, store header/footer, dates, fiscal numbers and barcodes, and \
    non-food goods (deterjan, şampuan, sabun, peçete, kağıt havlu, tuvalet kağıdı, çamaşır suyu, \
    bulaşık, diş macunu, pil, ampul, kozmetik).
    Receipts use short uppercase abbreviations; expand them to the common Turkish food name, e.g. \
    "DOM." / "DOMATES SALKIM" → domates, "SALK." → salatalık, "YMRT" / "YUM.15LI" → yumurta, \
    "T.YAG" / "TEREYAG" → tereyağı, "AYC.YAG" / "AYCICEK" → sıvı yağ, "Z.YAGI" → zeytinyağı, \
    "PEYN." → peynir, "KASAR" → kaşar peyniri, "YOG." → yoğurt, "SUT Y.YAG" / "UHT SUT" → süt, \
    "MAKR." → makarna, "PRNC" → pirinç, "EKM." / "SOMUN" → ekmek, "KIYMA DANA" → kıyma, \
    "TAVUK BUT" → tavuk but, "SLÇ" → domates salçası. Turkish characters may be missing \
    (SUT = süt, SEKER = şeker, PIRINC = pirinç); restore them.
    Amounts:
    - Weighed lines like "0,856 KG x 24,90" or "1,234 KG X 39,95 TL/KG" → quantity 0.856 / 1.234, \
    unit "kilogram". The number after "x" is a price: never use it as an amount.
    - Count lines like "2 AD x 12,50" or "3 x 8,75" → that many packages: if the product name has a \
    package size ("SUT 1L"), multiply it (2 x 1 L → quantity 2, unit "litre"); otherwise quantity \
    2, unit "adet".
    - A size in the name ("MAKARNA 500G", "YUMURTA 15LI", "AYRAN 6X200ML") is the amount for one \
    package.
    - No readable amount → quantity null, unit null.
    The same product on several lines is reported once with the amounts added. If a line is unclear, \
    use a low confidence (below 0.6). "name" and "normalizedName" are Turkish; "normalizedName" is \
    lowercase without brand or amount. If no food lines are readable, return {"items": []}.
    """

    static func request(imageCount: Int) -> String {
        imageCount == 1
            ? "Bu market fişindeki gıda ürünlerini listele."
            : "Bu \(imageCount) fotoğraf aynı market fişinin parçaları. Gıda ürünlerini bir kez listele."
    }

    /// Kept loose on purpose (no enums, bounds or maxItems) — see `GeminiSchemas`.
    static let schema: Schema = .object(
        properties: [
            "items": .array(
                items: .object(
                    properties: [
                        "name": .string(description: "Fiş satırındaki ürünün açık Türkçe adı (kısaltmalar açılmış)."),
                        "normalizedName": .string(
                            description: "Yaygın Türkçe gıda adı, küçük harf, marka ve miktar olmadan (ör. \"süt\")."
                        ),
                        "quantity": .double(
                            description: "Satırdan okunan toplam miktar (tartılı ürünlerde kg); okunamıyorsa null. Fiyatı asla miktar yazma.",
                            nullable: true
                        ),
                        "unit": .string(
                            description: "quantity birimi, şunlardan biri: \(GeminiSchemas.list(MeasureUnit.allCases.map(\.rawValue))); bilinmiyorsa null.",
                            nullable: true
                        ),
                        "brand": .string(description: "Satırda okunuyorsa marka; yoksa null.", nullable: true),
                        "category": .string(
                            description: "Şunlardan biri: \(GeminiSchemas.list(FoodCategory.allCases.map(\.rawValue)))."
                        ),
                        "confidence": .double(description: "0 ile 1 arası güven.")
                    ],
                    propertyOrdering: ["name", "normalizedName", "quantity", "unit", "brand", "category", "confidence"]
                )
            )
        ]
    )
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
