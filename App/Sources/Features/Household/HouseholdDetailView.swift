import SwiftUI

/// Member of a household: invite code, members, leave / remove.
struct HouseholdDetailView: View {
    @Environment(HouseholdService.self) private var household
    let info: HouseholdInfo

    @State private var memberToRemove: HouseholdMember?
    @State private var isConfirmingLeave = false
    @State private var isConfirmingRotate = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text(info.name)
                        .typeStyle(.title1)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(info.members.count) kişi · ortak dolap ve alışveriş listesi")
                        .typeStyle(.meta)
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSoft)
                }
                .padding(.vertical, Space.s4)
                .accessibilityElement(children: .combine)
                .profileRow(separator: false, plain: true)
            }

            inviteSection
            membersSection
            leaveSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, Theme.minRowHeight)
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
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(info.formattedInviteCode)
                    .typeStyle(.numeralL)
                    .foregroundStyle(isExpired ? Color.inkSoft : Color.ink)
                    .textSelection(.enabled)
                    .accessibilityLabel("Davet kodu \(spelled(info.inviteCode))")
                    .accessibilityIdentifier("household_invite_code")
                expiryText
            }
            .padding(.vertical, Space.s2)
            .profileRow(separator: false)

            HStack(spacing: Space.s5) {
                if let expiry = info.inviteExpiresAt {
                    TimelineView(.explicit([Date.distantPast, expiry])) { context in
                        if !info.isInviteExpired(now: max(Date(), context.date)) {
                            ShareLink(item: info.shareMessage) {
                                Text("Kodu paylaş")
                            }
                            .buttonStyle(TextButtonStyle())
                            .accessibilityIdentifier("household_share")
                        }
                    }
                }
                if info.isOwner {
                    Button("Yeni kod oluştur") { isConfirmingRotate = true }
                        .buttonStyle(TextButtonStyle())
                }
            }
            .profileRow(separator: false)
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Davet kodu"))
        } footer: {
            ProfileFootnote(text: String(appLocalized: "Kod 7 gün geçerli. Kodu bilen herkes evine katılabilir; yalnızca birlikte yaşadığın kişilerle paylaş."))
        }
    }

    private var isExpired: Bool { info.isInviteExpired() }

    @ViewBuilder
    private var expiryText: some View {
        if let expiresAt = info.inviteExpiresAt {
            if isExpired {
                Text(info.isOwner ? "Süresi doldu. Yeni kod oluştur." : "Süresi doldu. Ev sahibinden yeni kod iste.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.accent)
            } else {
                Text("\(expiresAt, format: .dateTime.day().month(.wide)) tarihine kadar geçerli")
                    .typeStyle(.footnote)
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
        Section {
            ForEach(info.members) { member in
                memberRow(member)
                    .profileRow()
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
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Evdekiler"))
        }
    }

    /// Placeholder plate with the initial (no coloured disc), name, owner word.
    private func memberRow(_ member: HouseholdMember) -> some View {
        HStack(spacing: Space.s3) {
            PlateImage(assetName: nil, title: displayName(member), size: .xs)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.uid == info.currentUID ? String(appLocalized: "\(displayName(member)) (sen)") : displayName(member))
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                if member.role == .owner {
                    Text("Ev sahibi")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.olive)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Space.s2)
        .accessibilityElement(children: .combine)
        .accessibilityHint(canRemove(member) ? String(appLocalized: "Evden çıkarmak için işlemleri aç.") : "")
    }

    private var memberToRemoveName: String {
        memberToRemove.map { displayName($0) } ?? String(appLocalized: "Üye")
    }

    private func displayName(_ member: HouseholdMember) -> String {
        if let name = member.displayName, !name.isEmpty { return name }
        if member.uid == info.currentUID { return String(appLocalized: "Sen") }
        return member.role == .owner ? String(appLocalized: "Ev sahibi") : String(appLocalized: "Ev üyesi")
    }

    private func canRemove(_ member: HouseholdMember) -> Bool {
        info.isOwner && member.uid != info.currentUID
    }

    // MARK: Leave

    private var ownerBlocked: Bool { info.isOwner && info.hasOtherMembers }

    private var leaveSection: some View {
        Section {
            Button(leaveButtonTitle, role: .destructive) { isConfirmingLeave = true }
                .buttonStyle(TextButtonStyle(role: .destructive))
                .disabled(ownerBlocked)
                .accessibilityIdentifier("household_leave")
                .profileRow(separator: false)
            ProfileFootnote(text: ownerBlocked
                 ? String(appLocalized: "Önce diğer üyeleri çıkar. Ev sahibi, evde başka üye varken ayrılamaz.")
                 : String(appLocalized: "Kişisel dolabın hesabında olduğu gibi duruyor; ayrılınca ona dönersin."))
                .padding(.bottom, Space.s6)
                .profileRow(separator: false)
        }
    }

    private var leaveButtonTitle: String { info.isOwner ? String(appLocalized: "Evi kapat") : String(appLocalized: "Evden ayrıl") }

    private var leaveTitle: String { info.isOwner ? String(appLocalized: "Ev kapatılsın mı?") : String(appLocalized: "Evden ayrılmak istiyor musun?") }

    private var leaveMessage: String {
        info.isOwner
            ? String(appLocalized: "Evin ortak dolabı, alışveriş listesi ve davet kodu kalıcı olarak silinir. Kişisel dolabına dönersin.")
            : String(appLocalized: "Ortak dolaba erişimin kalkar. Kişisel dolabına dönersin.")
    }
}
