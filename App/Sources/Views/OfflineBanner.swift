import SwiftUI

/// Subtle pill shown while the device is offline. Tapping it folds it into a small icon chip so
/// it never hides a title for long. Purely informational: it does not block any interaction.
struct OfflineBanner: View {
    @State private var isCollapsed = false

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { isCollapsed.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "wifi.slash")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.amber)
                if !isCollapsed {
                    Text(OfflineCopy.banner)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .padding(.horizontal, isCollapsed ? 10 : 14)
            .padding(.vertical, 8)
            .background(Color.well, in: Capsule(style: .continuous))
            .overlay(Capsule(style: .continuous).strokeBorder(Color.saffron.opacity(0.55), lineWidth: 1))
            .softShadow(strength: 0.6)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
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

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if isOffline {
                    OfflineBanner()
                        .padding(.top, 4)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.85), value: isOffline)
            .onChange(of: isOffline) { _, offline in
                let text = offline ? OfflineCopy.banner : String(localized: "Tekrar çevrimiçisin.")
                AccessibilityNotification.Announcement(text).post()
            }
    }
}

/// Inline card for AI screens: replaces a red error with a calm offline note while disconnected.
struct OfflineNoticeCard: View {
    var message: String = OfflineCopy.ai
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "wifi.slash")
                    .foregroundStyle(Color.amber)
            }
            if let onRetry {
                Button("Tekrar dene", action: onRetry)
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("offline_retry")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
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
