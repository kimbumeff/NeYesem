import SwiftUI

/// v3 offline pill at the top while the device is offline: an `ink` capsule with `onInk` `meta`
/// text and a leading `wifi.slash`, floating with a soft shadow, at least 44pt tall. Tapping folds
/// it to the short "Çevrimdışı" so it never hides a title for long. Purely informational.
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
            .padding(.horizontal, Space.s4)
            .padding(.vertical, Space.s2)
            .frame(maxWidth: isCollapsed ? nil : .infinity, minHeight: Theme.minHit, alignment: .leading)
            .background(Capsule().fill(Color.ink))
            .objectShadow(0.8)
            .contentShape(Capsule())
        }
        .padding(.horizontal, Theme.screenMargin)
        .padding(.top, Space.s1)
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(OfflineCopy.banner)
        .accessibilityHint(isCollapsed
            ? String(appLocalized: "Ayrıntıyı göstermek için dokun")
            : String(appLocalized: "Küçültmek için dokun"))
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
                let text = offline ? OfflineCopy.banner : String(appLocalized: "Tekrar çevrimiçisin.")
                AccessibilityNotification.Announcement(text).post()
            }
    }
}

/// Calm offline note for AI screens (v3): a card with a `wifi.slash` disc, kicker "ÇEVRİMDIŞI",
/// the message in reading text, optional "Tekrar dene".
struct OfflineNoticeCard: View {
    var message: String = OfflineCopy.ai
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(spacing: Space.s2) {
                Image(systemName: "wifi.slash")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkSoft)
                    .frame(width: Space.s8, height: Space.s8)
                    .background(Circle().fill(Color.paper))
                    .accessibilityHidden(true)
                Kicker(OfflineCopy.bannerShort)
                    .accessibilityAddTraits(.isHeader)
            }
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
        .padding(Space.s4)
        .cardSurface()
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
