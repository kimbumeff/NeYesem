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
        let ai = AIClient(service: MockAIService(), gate: tracker, currentUID: { "fixture" }, defaults: defaults)
        ai.sharingAllowed = true
        let input = [Data([1, 2, 3])]
        let first = try await ai.scan(images: input)
        let second = try await ai.scan(images: input)
        XCTAssertEqual(first, second)
        XCTAssertEqual(tracker.remainingUses(.photoScan), 0)
        XCTAssertNil(ai.previousVision(ai.visionKey(.receiptScan, input)))
        XCTAssertNil(ai.previousVision(ai.visionKey(.photoScan, [Data([4])])))
        let key = ai.visionKey(.photoScan, input)
        ai.sharingAllowed = false
        XCTAssertNil(ai.previousVision(key))
    }
}
