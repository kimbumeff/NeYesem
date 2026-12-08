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
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Dolabı evdekilerle paylaş")
                        .font(.display(22))
                        .foregroundStyle(Color.ink)
                    Text("Bir ev kur ya da sana gelen kodla katıl. Ortak dolap ve alışveriş listesi herkeste anında güncellenir. Alerjilerin ve tercihlerin sana özel kalır.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
                TextField("Adın (evdekiler görür)", text: $memberName)
                    .textContentType(.givenName)
                    .accessibilityIdentifier("household_member_name")
            }

            Section {
                TextField("Evin adı, ör. Yılmazlar", text: $householdName)
                    .accessibilityIdentifier("household_name")
                Toggle("Dolabımı da eve taşı", isOn: $moveOnCreate)
                Button("Evi kur") {
                    Task { await household.create(name: householdName, memberName: memberName, movePantry: moveOnCreate) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                .accessibilityIdentifier("household_create")
            } header: {
                Text("Yeni ev kur")
            } footer: {
                Text(moveOnCreate
                     ? String(localized: "Dolabın ve alışveriş listen evin ortak listelerine kopyalanır. Kişisel dolabın hesabında olduğu gibi kalır.")
                     : String(localized: "Ev boş bir dolapla başlar. Kişisel dolabın hesabında olduğu gibi kalır; evden ayrılınca geri döner."))
            }

            Section {
                TextField("Davet kodu, ör. ABCD-EFGH", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    .accessibilityIdentifier("household_code")
                Toggle("Dolabımı da eve taşı", isOn: $moveOnJoin)
                Button("Eve katıl") {
                    Task { await household.join(code: code, memberName: memberName, movePantry: moveOnJoin) }
                }
                .buttonStyle(PrimaryButtonStyle(color: parsedCode == nil ? .inkSoft : .ink))
                .disabled(parsedCode == nil)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                .accessibilityIdentifier("household_join")
            } header: {
                Text("Bir eve katıl")
            } footer: {
                Text(moveOnJoin
                     ? String(localized: "Dolabındakiler evin ortak dolabına eklenir. Kişisel dolabın hesabında olduğu gibi kalır.")
                     : String(localized: "Evin dolabını görürsün. Kişisel dolabın hesabında saklı kalır; evden ayrılınca geri döner."))
            }
        }
        .readableContentWidth()
        .paperBackground()
        .disabled(household.isWorking)
    }
}
