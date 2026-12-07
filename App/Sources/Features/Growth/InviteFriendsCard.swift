import SwiftUI

/// "Arkadaşını davet et": an honest invite (no rewards, no tracking codes) that shares the
/// landing page with a personal note. A referral/rewards backend can be added later.
struct InviteFriendsCard: View {
    static let inviteMessage = String(localized: "Akşam \"ne yesem\" derdine son 🍲 Ne Yesem? dolabındakilerle yapabileceğin tarifleri gösteriyor, eksikleri alışveriş listesine ekliyor. Bence sen de seveceksin:")

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Text("🧑‍🍳")
                    .font(.system(size: 34))
                    .frame(width: 56, height: 56)
                    .background(Color.saffron.opacity(0.18), in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Arkadaşını davet et")
                        .font(.display(20))
                        .foregroundStyle(Color.ink)
                    Text("Mutfakta \"ne yesem\" diyen bir arkadaşın mı var? Ne Yesem?'i ona da göster.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ShareLink(
                item: GrowthLinks.landing,
                subject: Text("Ne Yesem?"),
                message: Text(Self.inviteMessage)
            ) {
                Label("Davet gönder", systemImage: "paperplane.fill")
            }
            .buttonStyle(PrimaryButtonStyle(color: .tomato))
            .accessibilityHint("Paylaşım menüsünü açar")
            .accessibilityIdentifier("invite_share")
        }
        .padding(18)
        .cardSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("invite_card")
    }
}
