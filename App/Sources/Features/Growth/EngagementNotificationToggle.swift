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
        VStack(alignment: .leading, spacing: Space.s2) {
            Toggle(isOn: binding) {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text("Akıllı öneriler")
                        .typeStyle(.body)
                        .foregroundStyle(Color.ink)
                    Text("Günde en fazla bir bildirim: akşam yemeği fikri, pazar menüsü hatırlatması. 22:00–08:00 arası sessiz.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.cobalt)
            .disabled(isBusy || !EngagementNotifications.shared.isEnabled)
            .accessibilityIdentifier("settings.engagementNotifications")

            if isPermissionDenied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Text("Bildirim izni kapalı — Ayarlar'dan aç")
                        .typeStyle(.footnote)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(TextButtonStyle())
                .accessibilityIdentifier("engagement.openSettings")
            }
        }
        .motion(.state, value: isPermissionDenied)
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
