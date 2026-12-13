import NeYesemCore
import SwiftUI

/// Not in a household yet: create one, or join with a code.
struct HouseholdSetupView: View {
    @Environment(HouseholdService.self) private var household
    @State private var memberName: String
    @State private var householdName = ""
    @State private var moveOnCreate = true
    @State private var code = ""
    @State private var moveOnJoin = false

    init(suggestedName: String) {
        _memberName = State(initialValue: suggestedName)
    }

    private var parsedCode: String? { InviteCode.parse(code) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                intro
                createBlock
                joinBlock
            }
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .paperBackground()
        .disabled(household.isWorking)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Dolabı evdekilerle paylaş")
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Bir ev kur ya da sana gelen kodla katıl. Ortak dolap ve alışveriş listesi herkeste anında güncellenir. Alerjilerin ve tercihlerin sana özel kalır.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            TextField("Adın (evdekiler görür)", text: $memberName)
                .textContentType(.givenName)
                .typeStyle(.body)
                .folioField()
                .accessibilityIdentifier("household_member_name")
        }
    }

    /// The screen's one coral fill: "Evi kur". Joining is the Secondary path.
    private var createBlock: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Yeni ev kur"))
            TextField("Evin adı, ör. Yılmazlar", text: $householdName)
                .typeStyle(.body)
                .folioField()
                .accessibilityIdentifier("household_name")
            FolioToggleRow(String(appLocalized: "Dolabımı da eve taşı"), isOn: $moveOnCreate)
            Text(moveOnCreate
                 ? String(appLocalized: "Dolabın ve alışveriş listen evin ortak listelerine kopyalanır. Kişisel dolabın hesabında olduğu gibi kalır.")
                 : String(appLocalized: "Ev boş bir dolapla başlar. Kişisel dolabın hesabında olduğu gibi kalır; evden ayrılınca geri döner."))
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Evi kur") {
                Task { await household.create(name: householdName, memberName: memberName, movePantry: moveOnCreate) }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("household_create")
        }
    }

    private var joinBlock: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Bir eve katıl"), variant: .headline)
            TextField("Davet kodu, ör. ABCD-EFGH", text: $code)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.system(.body, design: .monospaced))
                .folioField()
                .accessibilityIdentifier("household_code")
            FolioToggleRow(String(appLocalized: "Dolabımı da eve taşı"), isOn: $moveOnJoin)
            Text(moveOnJoin
                 ? String(appLocalized: "Dolabındakiler evin ortak dolabına eklenir. Kişisel dolabın hesabında olduğu gibi kalır.")
                 : String(appLocalized: "Evin dolabını görürsün. Kişisel dolabın hesabında saklı kalır; evden ayrılınca geri döner."))
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Eve katıl") {
                Task { await household.join(code: code, memberName: memberName, movePantry: moveOnJoin) }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(parsedCode == nil)
            .accessibilityIdentifier("household_join")
        }
    }
}
