import SwiftUI

/// "Arkadaşını davet et" (a Profil row, no card): an honest invite (no rewards, no tracking codes) that shares the
/// landing page with a personal note. A referral/rewards backend can be added later.
struct InviteFriendsCard: View {
    static var inviteMessage: String {
        String(appLocalized: "Akşam \"ne yesem\" derdine son 🍲 Ne Yesem? dolabındakilerle yapabileceğin tarifleri gösteriyor, eksikleri alışveriş listesine ekliyor. Bence sen de seveceksin:")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Arkadaşını davet et")
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Mutfakta \"ne yesem\" diyen bir arkadaşın mı var? Ne Yesem?'i ona da göster.")
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            ShareLink(
                item: GrowthLinks.appStore,
                subject: Text("Ne Yesem?"),
                message: Text(Self.inviteMessage)
            ) {
                Text("Davet gönder")
            }
            .buttonStyle(TextButtonStyle())
            .accessibilityHint("Paylaşım menüsünü açar")
            .accessibilityIdentifier("invite_share")
        }
        .padding(.vertical, Space.s1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("invite_card")
    }
}
