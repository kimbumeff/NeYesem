import SwiftUI
import UIKit

/// Settings row (inside a `Form`/`List` section): "Akıllı öneriler" — at most one helpful
/// notification a day. Shows a Settings shortcut when permission was refused.
struct EngagementNotificationToggle: View {
    @Environment(\.openURL) private var openURL
    @State private var isOn = false
    @State private var isPermissionDenied = false
    @State private var isBusy = false

    private var binding: Binding<Bool> {
        Binding(
            get: { isOn },
            set: { newValue in
                isOn = newValue
                Task { await apply(newValue) }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: binding) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Akıllı öneriler")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.ink)
                    Text("Günde en fazla bir bildirim: akşam yemeği fikri, pazar menüsü hatırlatması. 22:00–08:00 arası sessiz.")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.olive)
            .disabled(isBusy || !EngagementNotifications.shared.isEnabled)
            .accessibilityIdentifier("settings.engagementNotifications")

            if isPermissionDenied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("Bildirim izni kapalı — Ayarlar'dan aç", systemImage: "bell.slash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.tomato)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("engagement.openSettings")
            }
        }
        .padding(.vertical, 2)
        .animation(.easeOut(duration: 0.2), value: isPermissionDenied)
        .task { await load() }
    }

    private func load() async {
        let notifications = EngagementNotifications.shared
        isOn = await notifications.resolvedPreference()
        isPermissionDenied = await notifications.authorizationStatus() == .denied
    }

    private func apply(_ enabled: Bool) async {
        isBusy = true
        let notifications = EngagementNotifications.shared
        let effective = await notifications.setPreference(enabled)
        let status = await notifications.authorizationStatus()
        isOn = effective
        isPermissionDenied = status == .denied
        isBusy = false
    }
}
