import XCTest
@testable import NeYesem

final class KitchenHostTests: XCTestCase {
    @MainActor func testLegacySwitchEraseAndRestore() async throws { try await KitchenHostProbe.upgrade() }
    @MainActor func testOfflineReopenReconnectAndStaleFetch() async throws { try await KitchenHostProbe.reconnect() }
    @MainActor func testMalformedCollectionsAndTombstones() async throws { try KitchenHostProbe.badData() }
    @MainActor func testFailedWriteAndRecovery() async throws { try await KitchenHostProbe.writeFailure() }
}
