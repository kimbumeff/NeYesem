import SwiftUI

/// Member of a household: invite code, members, leave / remove.
struct HouseholdDetailView: View {
    @Environment(HouseholdService.self) private var household
    let info: HouseholdInfo

    @State private var memberToRemove: HouseholdMember?
    @State private var isConfirmingLeave = false
    @State private var isConfirmingRotate = false

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(info.name)
                        .font(.display(26))
                        .foregroundStyle(Color.ink)
                    Text("\(info.members.count) kişi · ortak dolap ve alışveriş listesi")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            inviteSection
            membersSection
            leaveSection
        }
        .readableContentWidth()
        .paperBackground()
        .disabled(household.isWorking)
        .confirmationDialog(
            "\(memberToRemoveName) evden çıkarılsın mı?",
            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } }),
            titleVisibility: .visible,
            presenting: memberToRemove
        ) { member in
            Button("Evden çıkar", role: .destructive) {
                Task { await household.remove(memberUID: member.uid) }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Ortak dolaba erişimi kalkar. Kendi kişisel dolabı olduğu gibi kalır.")
        }
        .confirmationDialog(leaveTitle, isPresented: $isConfirmingLeave, titleVisibility: .visible) {
            Button(leaveButtonTitle, role: .destructive) {
                Task { await household.leave() }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(leaveMessage)
        }
        .confirmationDialog("Yeni kod oluşturulsun mu?", isPresented: $isConfirmingRotate, titleVisibility: .visible) {
            Button("Yeni kod oluştur") {
                Task { await household.rotateCode() }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Eski kod hemen geçersiz olur. Evdekiler etkilenmez.")
        }
    }

    // MARK: Invite

    private var inviteSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(info.formattedInviteCode)
                    .font(.system(size: 32, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isExpired ? Color.inkSoft : Color.ink)
                    .textSelection(.enabled)
                    .accessibilityLabel("Davet kodu \(spelled(info.inviteCode))")
                    .accessibilityIdentifier("household_invite_code")
                expiryText
            }
            .padding(.vertical, 6)

            if !isExpired {
                ShareLink(item: info.shareMessage) {
                    Label("Kodu paylaş", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("household_share")
            }
            if info.isOwner {
                Button {
                    isConfirmingRotate = true
                } label: {
                    Label("Yeni kod oluştur", systemImage: "arrow.triangle.2.circlepath")
                }
            }
        } header: {
            Text("Davet kodu")
        } footer: {
            Text("Kod 7 gün geçerli. Kodu bilen herkes evine katılabilir; yalnızca birlikte yaşadığın kişilerle paylaş.")
        }
    }

    private var isExpired: Bool { info.isInviteExpired() }

    @ViewBuilder
    private var expiryText: some View {
        if let expiresAt = info.inviteExpiresAt {
            if isExpired {
                Text(info.isOwner ? "Süresi doldu. Yeni kod oluştur." : "Süresi doldu. Ev sahibinden yeni kod iste.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.tomato)
            } else {
                Text("\(expiresAt, format: .dateTime.day().month(.wide)) tarihine kadar geçerli")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
        }
    }

    /// "A B C D E F G H" so VoiceOver reads characters, not a word.
    private func spelled(_ code: String) -> String {
        code.map(String.init).joined(separator: " ")
    }

    // MARK: Members

    private var membersSection: some View {
        Section("Evdekiler") {
            ForEach(info.members) { member in
                memberRow(member)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if canRemove(member) {
                            Button("Çıkar", role: .destructive) { memberToRemove = member }
                        }
                    }
                    .contextMenu {
                        if canRemove(member) {
                            Button("Evden çıkar", systemImage: "person.badge.minus", role: .destructive) {
                                memberToRemove = member
                            }
                        }
                    }
            }
        }
    }

    private func memberRow(_ member: HouseholdMember) -> some View {
        HStack(spacing: 12) {
            Text(String(displayName(member).prefix(1)).uppercased(with: Locale(identifier: "tr_TR")))
                .font(.display(17, weight: .bold))
                .foregroundStyle(Color.paper)
                .frame(width: 36, height: 36)
                .background(member.role == .owner ? Color.olive : Color.inkSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.uid == info.currentUID ? String(localized: "\(displayName(member)) (sen)") : displayName(member))
                    .foregroundStyle(Color.ink)
                if member.role == .owner {
                    Text("Ev sahibi")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.olive)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityHint(canRemove(member) ? String(localized: "Evden çıkarmak için işlemleri aç.") : "")
    }

    private var memberToRemoveName: String {
        memberToRemove.map { displayName($0) } ?? String(localized: "Üye")
    }

    private func displayName(_ member: HouseholdMember) -> String {
        if let name = member.displayName, !name.isEmpty { return name }
        if member.uid == info.currentUID { return String(localized: "Sen") }
        return member.role == .owner ? String(localized: "Ev sahibi") : String(localized: "Ev üyesi")
    }

    private func canRemove(_ member: HouseholdMember) -> Bool {
        info.isOwner && member.uid != info.currentUID
    }

    // MARK: Leave

    private var ownerBlocked: Bool { info.isOwner && info.hasOtherMembers }

    private var leaveSection: some View {
        Section {
            Button(leaveButtonTitle, role: .destructive) { isConfirmingLeave = true }
                .disabled(ownerBlocked)
                .accessibilityIdentifier("household_leave")
        } footer: {
            Text(ownerBlocked
                 ? String(localized: "Önce diğer üyeleri çıkar. Ev sahibi, evde başka üye varken ayrılamaz.")
                 : String(localized: "Kişisel dolabın hesabında olduğu gibi duruyor; ayrılınca ona dönersin."))
        }
    }

    private var leaveButtonTitle: String { info.isOwner ? String(localized: "Evi kapat") : String(localized: "Evden ayrıl") }

    private var leaveTitle: String { info.isOwner ? String(localized: "Ev kapatılsın mı?") : String(localized: "Evden ayrılmak istiyor musun?") }

    private var leaveMessage: String {
        info.isOwner
            ? String(localized: "Evin ortak dolabı, alışveriş listesi ve davet kodu kalıcı olarak silinir. Kişisel dolabına dönersin.")
            : String(localized: "Ortak dolaba erişimin kalkar. Kişisel dolabına dönersin.")
    }
}
