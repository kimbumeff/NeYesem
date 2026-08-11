import SwiftUI

// Importers/Callers: Features/Settings/SettingsView.swift (will embed HouseholdView)
// Affected API: HouseholdViewModel, Household, HouseholdMember, MemberRole
// Data Schemas: Household, HouseholdMember, MemberRole (from Services/HouseholdService.swift)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

struct HouseholdView: View {
    @StateObject var viewModel: HouseholdViewModel
    @State private var showingCreateHousehold = false
    @State private var showingJoinHousehold = false
    @State private var showingInviteMember = false
    @State private var showingRenameHousehold = false
    @State private var newHouseholdName = ""
    @State private var joinInviteCode = ""
    @State private var inviteEmail = ""
    @State private var inviteRole: MemberRole = .member
    @State private var renameText = ""
    @State private var showingLeaveAlert = false
    @State private var showingDeleteAlert = false

    var body: some View {
        Group {
            if let household = viewModel.currentHousehold {
                householdDetailView(household)
            } else {
                noHouseholdView
            }
        }
        .navigationTitle("Hane Paylaşımı")
        .alert(item: Binding<AlertItem?>(
            get: { viewModel.errorMessage.map { AlertItem(message: $0) } },
            set: { _ in viewModel.clearError() }
        )) { alertItem in
            Alert(title: Text("Hata"), message: Text(alertItem.message), dismissButton: .default(Text("Tamam")))
        }
        .sheet(isPresented: $showingCreateHousehold) {
            createHouseholdSheet
        }
        .sheet(isPresented: $showingJoinHousehold) {
            joinHouseholdSheet
        }
        .sheet(isPresented: $showingInviteMember) {
            inviteMemberSheet
        }
        .sheet(isPresented: $showingRenameHousehold) {
            renameHouseholdSheet
        }
        .alert("Haneyi Terk Et", isPresented: $showingLeaveAlert) {
            Button("İptal", role: .cancel) { }
            Button("Terk Et", role: .destructive) {
                viewModel.leaveHousehold()
            }
        } message: {
            if viewModel.currentHousehold?.isOwner == true {
                Text("Bu haneyi silmek istediğinizden emin misiniz? Bu işlem geri alınamaz ve tüm veriler silinecektir.")
            } else {
                Text("Bu haneden ayrılmak istediğinizden emin misiniz?")
            }
        }
    }

    // MARK: - No Household View

    private var noHouseholdView: some View {
        List {
            Section {
                VStack(spacing: 20) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)

                    Text("Henüz bir haneniz yok")
                        .font(.headline)
                        .multilineTextAlignment(.center)

                    Text("Hane oluşturup aile üyelerinizi davet ederek ortak envanter ve alışveriş listesi paylaşabilirsiniz.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            }

            Section(header: Text("İşlemler")) {
                Button(action: {
                    showingCreateHousehold = true
                }) {
                    Label("Hane Oluştur", systemImage: "plus.circle.fill")
                        .font(.headline)
                }
                .accessibilityIdentifier("button_create_household")

                Button(action: {
                    showingJoinHousehold = true
                }) {
                    Label("Haneye Katıl", systemImage: "person.badge.plus")
                        .font(.headline)
                }
                .accessibilityIdentifier("button_join_household")
            }
        }
        .listStyle(InsetGroupedListStyle())
        .accessibilityIdentifier("screen_household_no_household")
    }

    // MARK: - Household Detail View

    private func householdDetailView(_ household: Household) -> some View {
        List {
            Section(header: Text("Hane Bilgileri")) {
                HStack {
                    Image(systemName: "house.fill")
                        .foregroundColor(.blue)
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(household.name)
                            .font(.headline)
                        Text("Davet Kodu: \(household.inviteCode)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .monospaced()
                    }
                    Spacer()
                    if viewModel.isOwner {
                        Image(systemName: "crown.fill")
                            .foregroundColor(.yellow)
                    }
                }
                .accessibilityIdentifier("household_info_card")

                HStack {
                    Button(action: {
                        renameText = household.name
                        showingRenameHousehold = true
                    }) {
                        Label("Adı Değiştir", systemImage: "pencil")
                    }
                    .accessibilityIdentifier("button_rename_household")

                    Spacer()

                    if viewModel.isOwner {
                        ShareLink(item: household.inviteCode, subject: Text("NeYesem Davet Kodu"), message: Text("Bu kodu kullanarak haneye katılabilirsiniz: \(household.inviteCode)")) {
                            Label("Davet Kodu Paylaş", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("button_share_invite_code")
                    } else {
                        Button(action: {
                            UIPasteboard.general.string = household.inviteCode
                        }) {
                            Label("Kodu Kopyala", systemImage: "doc.on.doc")
                        }
                        .accessibilityIdentifier("button_copy_invite_code")
                    }
                }
            }

            Section(header: Text("Üyeler (\(viewModel.householdMembers.count))")) {
                ForEach(viewModel.householdMembers) { member in
                    memberRow(member)
                }

                if viewModel.canManageMembers {
                    Button(action: {
                        showingInviteMember = true
                    }) {
                        Label("Üye Davet Et", systemImage: "person.badge.plus")
                            .foregroundColor(.blue)
                    }
                    .accessibilityIdentifier("button_invite_member")
                }
            }

            if viewModel.isOwner {
                Section(header: Text("Tehlikeli İşlemler")) {
                    Button(role: .destructive, action: {
                        showingDeleteAlert = true
                    }) {
                        Label("Haneyi Sil", systemImage: "trash")
                    }
                    .accessibilityIdentifier("button_delete_household")
                    .alert("Haneyi Sil", isPresented: $showingDeleteAlert) {
                        Button("İptal", role: .cancel) { }
                        Button("Sil", role: .destructive) {
                            viewModel.leaveHousehold()
                        }
                    } message: {
                        Text("Bu haneyi ve tüm verilerini kalıcı olarak silmek istediğinizden emin misiniz? Bu işlem geri alınamaz.")
                    }
                }
            } else {
                Section(header: Text("Tehlikeli İşlemler")) {
                    Button(role: .destructive, action: {
                        showingLeaveAlert = true
                    }) {
                        Label("Haneden Ayrıl", systemImage: "person.badge.minus")
                    }
                    .accessibilityIdentifier("button_leave_household")
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .accessibilityIdentifier("screen_household_detail")
    }

    // MARK: - Member Row

    private func memberRow(_ member: HouseholdMember) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(member.userEmail)
                    .font(.subheadline)
                Text(member.role.rawValue.capitalized)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("Katılma: \(member.joinedAt, style: .date)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if viewModel.canManageMembers && member.userId != Auth.auth().currentUser?.uid {
                Menu {
                    ForEach(MemberRole.allCases, id: \.self) { role in
                        Button(role.rawValue.capitalized) {
                            if role != member.role {
                                viewModel.updateMemberRole(member, role: role)
                            }
                        }
                    }

                    Divider()

                    Button(role: .destructive, action: {
                        viewModel.removeMember(member)
                    }) {
                        Label("Kaldır", systemImage: "person.badge.minus")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundColor(.secondary)
                }
                .accessibilityIdentifier("menu_member_\(member.id.uuidString.prefix(8))")
            } else if member.userId == Auth.auth().currentUser?.uid {
                Image(systemName: "person.fill.checkmark")
                    .foregroundColor(.green)
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("row_member_\(member.id.uuidString.prefix(8))")
    }

    // MARK: - Sheets

    private var createHouseholdSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Hane Bilgileri")) {
                    TextField("Hane adı (örn: Bizim Ev)", text: $newHouseholdName)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }

                Section {
                    Text("Hane oluşturulduğunda otomatik olarak sahibi siz olursunuz. Diğer üyeleri davet edebilir, ortak envanter ve alışveriş listesi paylaşabilirsiniz.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Yeni Hane")
            .navigationBarItems(
                leading: Button("İptal") {
                    showingCreateHousehold = false
                    newHouseholdName = ""
                },
                trailing: Button("Oluştur") {
                    viewModel.createHousehold(name: newHouseholdName)
                    showingCreateHousehold = false
                    newHouseholdName = ""
                }
                .disabled(newHouseholdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
        .accessibilityIdentifier("sheet_create_household")
    }

    private var joinHouseholdSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Davet Kodu")) {
                    TextField("6 haneli kod (örn: ABC123)", text: $joinInviteCode)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.allCharacters)
                        .disableAutocorrection(true)
                }

                Section {
                    Text("Davet kodu hane sahibi tarafından paylaşılır. Kodu girip 'Katıl' butonuna basarak haneye katılabilirsiniz.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Haneye Katıl")
            .navigationBarItems(
                leading: Button("İptal") {
                    showingJoinHousehold = false
                    joinInviteCode = ""
                },
                trailing: Button("Katıl") {
                    viewModel.joinHousehold(inviteCode: joinInviteCode)
                    showingJoinHousehold = false
                    joinInviteCode = ""
                }
                .disabled(joinInviteCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
        .accessibilityIdentifier("sheet_join_household")
    }

    private var inviteMemberSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Üye Bilgileri")) {
                    TextField("E-posta adresi", text: $inviteEmail)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    Picker("Rol", selection: $inviteRole) {
                        ForEach(MemberRole.allCases, id: \.self) { role in
                            Text(role.rawValue.capitalized).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Text("Sahip: Tüm yetkilere sahip, haneyi silebilir")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Yönetici: Üyeleri yönetebilir, haneyi silemez")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Üye: Sadece görüntüleyebilir ve eşya ekleyebilir")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Üye Davet Et")
            .navigationBarItems(
                leading: Button("İptal") {
                    showingInviteMember = false
                    inviteEmail = ""
                    inviteRole = .member
                },
                trailing: Button("Davet Et") {
                    viewModel.inviteMember(email: inviteEmail, role: inviteRole)
                    showingInviteMember = false
                    inviteEmail = ""
                    inviteRole = .member
                }
                .disabled(inviteEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
        .accessibilityIdentifier("sheet_invite_member")
    }

    private var renameHouseholdSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Yeni Ad")) {
                    TextField("Hane adı", text: $renameText)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
            }
            .navigationTitle("Hane Adını Değiştir")
            .navigationBarItems(
                leading: Button("İptal") {
                    showingRenameHousehold = false
                    renameText = ""
                },
                trailing: Button("Kaydet") {
                    viewModel.updateHouseholdName(renameText)
                    showingRenameHousehold = false
                    renameText = ""
                }
                .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
        .accessibilityIdentifier("sheet_rename_household")
    }
}

// MARK: - Alert Item for Error Handling

struct AlertItem: Identifiable {
    let id = UUID()
    let message: String
}

struct HouseholdView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            HouseholdView(viewModel: HouseholdViewModel(authManager: AuthManager.shared))
        }
    }
}