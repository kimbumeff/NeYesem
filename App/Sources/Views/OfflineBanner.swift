import SwiftUI

/// Full-width strip at the top while the device is offline (SYSTEM.md §5.14): `ink` fill, `onInk`
/// `meta` text, leading `wifi.slash`, square, at least 44pt tall. Tapping folds it to the short
/// "Çevrimdışı" so it never hides a title for long. Purely informational.
struct OfflineBanner: View {
    @State private var isCollapsed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) { isCollapsed.toggle() }
        } label: {
            HStack(spacing: Space.s2) {
                Image(systemName: "wifi.slash")
                    .fontWeight(.medium)
                    .accessibilityHidden(true)
                Text(isCollapsed ? OfflineCopy.bannerShort : OfflineCopy.banner)
                    .typeStyle(.meta)
                    .lineLimit(isCollapsed ? 1 : 3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.onInk)
            .padding(.horizontal, Theme.screenMargin)
            .padding(.vertical, Space.s2)
            .frame(maxWidth: .infinity, minHeight: Theme.minHit, alignment: .leading)
            .background(Color.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(OfflineCopy.banner)
        .accessibilityHint(isCollapsed
            ? String(localized: "Ayrıntıyı göstermek için dokun")
            : String(localized: "Küçültmek için dokun"))
        .accessibilityIdentifier("offline_banner")
    }
}

/// Shows `OfflineBanner` at the top while `NetworkMonitor` reports no connection and announces
/// the change to VoiceOver. Without an injected monitor (previews) it does nothing.
private struct OfflineBannerModifier: ViewModifier {
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isOffline: Bool { network.map { !$0.isOnline } ?? false }

    /// Opacity + `Motion.appearRise`; opacity only under Reduce Motion.
    private var bannerTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .offset(y: -Motion.appearRise))
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if isOffline {
                    OfflineBanner()
                        .transition(bannerTransition)
                }
            }
            .motion(.appear, value: isOffline)
            .onChange(of: isOffline) { _, offline in
                let text = offline ? OfflineCopy.banner : String(localized: "Tekrar çevrimiçisin.")
                AccessibilityNotification.Announcement(text).post()
            }
    }
}

/// Calm offline note for AI screens (EmptyBlock `.offline` variant, SYSTEM.md §5.14): kicker
/// "ÇEVRİMDIŞI", the message in reading text, optional "Tekrar dene". No card.
struct OfflineNoticeCard: View {
    var message: String = OfflineCopy.ai
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Rule(.section)
            Kicker(OfflineCopy.bannerShort)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let onRetry {
                Button("Tekrar dene", action: onRetry)
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, Space.s2)
                    .accessibilityIdentifier("offline_retry")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("offline_notice")
    }
}

extension View {
    /// Attach once near the root (see NetworkMonitor wiring in docs/perf.md).
    func offlineBanner() -> some View {
        modifier(OfflineBannerModifier())
    }
}

#Preview("Offline banner") {
    VStack(spacing: 24) {
        OfflineBanner()
        OfflineNoticeCard(onRetry: {})
            .padding(.horizontal)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .paperBackground()
}
