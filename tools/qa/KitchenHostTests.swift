import NeYesemCore
import XCTest
@testable import NeYesem

final class KitchenHostTests: XCTestCase {
    @MainActor func testLegacySwitchEraseAndRestore() async throws { try await KitchenHostProbe.upgrade() }
    @MainActor func testOfflineReopenReconnectAndStaleFetch() async throws { try await KitchenHostProbe.reconnect() }
    @MainActor func testMalformedCollectionsAndTombstones() async throws { try KitchenHostProbe.badData() }
    @MainActor func testFailedWriteAndRecovery() async throws { try await KitchenHostProbe.writeFailure() }
}

extension KitchenHostTests {
    @MainActor func testReplayIsScopedAndDoesNotConsumeTwice() async throws {
        let suite = "test.replay." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let tracker = UsageTracker(subscriptions: SubscriptionStore(isEnabled: false), defaults: defaults, usesCloud: false)
        let paid = PaidImageGate()
        let ai = AIClient(service: MockAIService(), gate: paid, currentUID: { "fixture" }, defaults: defaults)
        ai.sharingAllowed = true
        let input = [Data([1, 2, 3])]
        let first = try await ai.scan(images: input)
        let second = try await ai.scan(images: input)
        XCTAssertEqual(first, second)
        XCTAssertEqual(paid.used, 1)
        XCTAssertFalse(tracker.canUse(.photoScan))
        XCTAssertNil(ai.previousVision(ai.visionKey(.receiptScan, input)))
        XCTAssertNil(ai.previousVision(ai.visionKey(.photoScan, [Data([4])])))
        let key = ai.visionKey(.photoScan, input)
        ai.sharingAllowed = false
        XCTAssertNil(ai.previousVision(key))
    }
}

extension KitchenHostTests {
    @MainActor func testLocalFoodTips() throws {
        let tomato = try XCTUnwrap(KnowledgeContent.productNames["domates"])
        XCTAssertNotNil(tomato.displayStore)
        XCTAssertNotNil(tomato.displayChoose)
        XCTAssertEqual(KnowledgeContent.foodTip("Domates nasıl saklanır?"), tomato.displayStore)
        XCTAssertEqual(KnowledgeContent.foodTip("How do I choose tomato?"), tomato.displayChoose)
        XCTAssertNil(KnowledgeContent.foodTip("Bozuk domates nasıl saklanır?"))
        XCTAssertNil(KnowledgeContent.foodTip("Süt nasıl saklanır? Alerjim var."))
    }

    @MainActor func testPrintedFoodLimits() {
        let lines = ["DOMATES 49,90", "domates", "Tomato", "SÜT 2 L", "SÜT TOZU İÇERMEZ",
                     "elma 2 tablet", "kart 1234", "telefon 55555555", "yumurta kabı", "TOPLAM 145,99"]
        let items = PrintedFoodReader.candidates(lines, names: KnowledgeContent.productNames)
        XCTAssertEqual(items.map(\.normalizedName), ["domates", "süt"])
        XCTAssertTrue(items.allSatisfy { $0.quantity == nil && $0.unit == nil && $0.confidence < 0.6 })
    }
}

@MainActor private final class PaidImageGate: AIUsageGate {
    var hasPremium = true
    var used = 0
    func canUse(_ feature: AIFeature) -> Bool { used == 0 }
    func remainingUses(_ feature: AIFeature) -> Int? { nil }
    func reserve(_ feature: AIFeature) async -> Bool { canUse(feature) }
    func recordUse(_ feature: AIFeature) { used += 1 }
}

extension KitchenHostTests {
    @MainActor func testFreeNoCloudEvenWithConsent() async throws {
        let suite = "test.free." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let tracker = UsageTracker(subscriptions: SubscriptionStore(isEnabled: false), defaults: defaults, usesCloud: false)
        let ai = AIClient(service: MockAIService(), gate: tracker, currentUID: { "fixture" }, defaults: defaults)
        ai.sharingAllowed = true
        for feature in AIFeature.allCases {
            do { _ = try await ai.checkAccess(feature); XCTFail("free dispatch") }
            catch { XCTAssertEqual(error, .quotaExceeded(feature)) }
            XCTAssertFalse(tracker.canUse(feature))
        }
        XCTAssertEqual(AIFeature.allCases.count, 7)
    }
}
