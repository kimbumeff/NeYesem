import StoreKit
import SwiftUI

/// "Kod kullan": Apple's offer-code sheet, for Premium codes made in App Store Connect
/// (e.g. "3 ay ücretsiz" for friends or press). Apple validates and redeems the code; the
/// resulting subscription arrives through the usual transaction updates, so this only refreshes.
struct RedeemCodeButton: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var isRedeeming = false

    var body: some View {
        Button("Kod kullan") { isRedeeming = true }
            .buttonStyle(TextButtonStyle())
            .frame(minHeight: Theme.minHit)
            .accessibilityHint(Text("Premium kodunu App Store'da kullanır"))
            .accessibilityIdentifier("premium_redeem_code")
            .offerCodeRedemption(isPresented: $isRedeeming) { _ in
                // Success or cancel: re-read entitlements either way (a redeemed code shows up there).
                Task { await subscriptions.refreshEntitlements() }
            }
    }
}
