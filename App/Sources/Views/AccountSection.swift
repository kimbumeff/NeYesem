import AuthenticationServices
import SwiftUI

/// Profile section for the optional account (profile.md ①): a plain statement block, the system
/// Sign in with Apple button (HIG), Google and email as secondary choices; signed in: one honest
/// status line, sync retry, sign-out and the coral "Hesabı sil" text action.
struct AccountSection: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AccountService.self) private var account
    @Environment(HouseholdService.self) private var household
    @Environment(\.colorScheme) private var colorScheme
    @State private var isConfirmingSignOut = false
    @State private var isConfirmingDeletion = false
    @State private var isShowingEmailSignIn = false

    var body: some View {
        Section {
            // Presentations hang off the content row, which is the one on screen when they open:
            // a grouped list drops the section header once it scrolls away.
            content
                .disabled(account.isWorking)
                .padding(.bottom, Space.s2)
                .alert(
                    "Bir sorun oluştu",
                    isPresented: Binding(
                        get: { account.errorMessage != nil && !isConfirmingDeletion && !isShowingEmailSignIn },
                        set: { if !$0 { account.errorMessage = nil } }
                    ),
                    actions: { Button("Tamam", role: .cancel) {} },
                    message: { Text(account.errorMessage ?? "") }
                )
                .confirmationDialog("Çıkış yapılsın mı?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                    Button("Çıkış yap", role: .destructive) { account.signOut() }
                    Button("Vazgeç", role: .cancel) {}
                } message: {
                    Text(signOutMessage)
                }
                .sheet(isPresented: $isConfirmingDeletion) {
                    DeleteAccountSheet()
                }
                .sheet(isPresented: $isShowingEmailSignIn) {
                    EmailSignInSheet()
                }
                .profileRow(separator: false)
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Hesap"))
        }
    }

    @ViewBuilder
    private var content: some View {
        switch account.state {
        case .unavailable:
            statement(detail: String(appLocalized: "Bu sürümde hesap ve bulut yedekleme kapalı."))
        case .signedOut:
            signedOutContent
        case let .signedIn(user):
            signedInContent(user)
        }
    }

    private var signOutMessage: String {
        store.syncStatus == .on
            ? String(appLocalized: "Bu hesap için ayrılan kayıtlar çıkıştan sonra görünmez. Aynı hesapla giriş yapınca yeniden açılır.")
            : String(appLocalized: "Eşitleme tamamlanmadı. Bu cihazdaki kayıtlara aynı hesapla yeniden giriş yaparak ulaşabilirsin.")
    }

    /// "Bu cihazda saklanıyor." + explanation, one VoiceOver element.
    private func statement(detail: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Bu cihazda saklanıyor.")
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
            Text(verbatim: detail)
                .typeStyle(.callout)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s2)
        .accessibilityElement(children: .combine)
    }

    private var signedOutContent: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            statement(detail: String(appLocalized: "Giriş yaparsan dolabın, alışveriş listen ve tercihlerin hesabına yedeklenir; telefon değiştirsen de kaybolmaz."))
            SignInWithAppleButton(.signIn) { request in
                account.prepare(request)
            } onCompletion: { result in
                Task { await account.signIn(with: result) }
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 48)
            .accessibilityIdentifier("sign_in_apple")
            if account.isGoogleAvailable {
                GoogleSignInButton { Task { await account.signInWithGoogle() } }
            }
            Button {
                isShowingEmailSignIn = true
            } label: {
                HStack(spacing: Space.s1) {
                    Text("E-posta ile devam et")
                    Image(systemName: "arrow.right")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(TextButtonStyle())
            .accessibilityIdentifier("sign_in_email")
            Text("Giriş isteğe bağlı. Dolabını ve listeni hesap açmadan kullanabilirsin. AI için giriş ve paylaşım izni gerekir.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func signedInContent(_ user: AccountUser) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            LabeledContent("Giriş", value: user.email ?? user.displayName ?? String(appLocalized: "Hesap"))
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
            HStack(alignment: .firstTextBaseline) {
                Text("Senkron")
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                Spacer()
                syncLabel
                    .typeStyle(.meta)
            }
            .accessibilityElement(children: .combine)
            if store.syncStatus == .failed {
                Button("Senkronu yeniden dene") {
                    Task { await CloudSession.reconnect(store: store, account: account, household: household) }
                }
                .buttonStyle(TextButtonStyle())
            }
            Text("Değişiklikler internet yokken de kaydedilir, bağlantı gelince eşitlenir.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.s5) {
                Button("Çıkış yap") { isConfirmingSignOut = true }
                    .buttonStyle(TextButtonStyle())
                Button("Hesabı sil", role: .destructive) { isConfirmingDeletion = true }
                    .buttonStyle(TextButtonStyle(role: .destructive))
            }
        }
        .padding(.vertical, Space.s2)
    }

    /// Status word (not colour alone): Açık olive, Bağlanıyor inkSoft, Sorun var mustard.
    @ViewBuilder
    private var syncLabel: some View {
        switch store.syncStatus {
        case .on:
            Text("Açık").foregroundStyle(Color.olive)
        case .connecting:
            HStack(spacing: Space.s1) {
                ProgressView()
                Text("Bağlanıyor")
            }
            .foregroundStyle(Color.inkSoft)
        case .failed:
            Text("Sorun var").foregroundStyle(Color.mustard)
        case .off:
            Text("Kapalı").foregroundStyle(Color.inkSoft)
        }
    }
}

/// Account deletion requires a fresh Apple verification; the button doubles as the confirmation.
private struct DeleteAccountSheet: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AccountService.self) private var account
    @Environment(HouseholdService.self) private var household
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(UsageTracker.self) private var usage
    @State private var password = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s4) {
                    Kicker(String(appLocalized: "Bu işlem geri alınamaz"), color: .accent)
                    Text("Hesabın ve kişisel mutfak verilerin silinir. Bu cihazda hesabına bağlı tabak geçmişi de silinir. Aylık AI sayaçları ve eski sürümdeki hesapsız geçmiş kalabilir. Hesabı silmek Apple aboneliğini iptal etmez. İptal etmezsen ücret alınmaya devam edebilir. \(verifyHint)")
                        .typeStyle(.reading)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        Link("Aboneliği yönet", destination: url)
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("deletion_manage_subscription")
                    }
                    if let message = account.errorMessage {
                        Text(message)
                            .typeStyle(.footnote)
                            .foregroundStyle(Color.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if account.isWorking {
                        LoadingLine(text: String(appLocalized: "Siliniyor…"))
                    } else {
                        verifyButton
                    }
                }
                .screenMargin()
                .padding(.vertical, Space.s4)
            }
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("Hesabı sil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }.disabled(account.isWorking)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.raised)
        .interactiveDismissDisabled(account.isWorking)
        .onDisappear { account.errorMessage = nil }
    }

    private var verifyHint: String {
        switch account.signInProvider {
        case .apple: String(appLocalized: "Devam etmek için Apple ile kimliğini doğrula. Silme sonrası bağlantı kalırsa Ayarlar → adın → Apple ile Giriş Yap bölümünde Ne Yesem’i seçip Sil’e dokun.")
        case .google: String(appLocalized: "Devam etmek için Google ile kimliğini doğrula.")
        case .email: String(appLocalized: "Devam etmek için şifreni yaz.")
        }
    }

    @ViewBuilder
    private var verifyButton: some View {
        switch account.signInProvider {
        case .apple:
            SignInWithAppleButton(.continue) { request in
                account.prepare(request)
            } onCompletion: { result in
                Task { await delete(.apple(result)) }
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 48)
        case .google:
            GoogleSignInButton { Task { await delete(.google) } }
        case .email:
            SecureField("Şifre", text: $password)
                .textContentType(.password)
                .typeStyle(.body)
                .folioField(fill: .paper)
            Button(role: .destructive) {
                Task { await delete(.password(password)) }
            } label: {
                Text("Hesabı kalıcı olarak sil")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(password.isEmpty)
        }
    }

    private func delete(_ proof: Reauthentication) async {
        guard let uid = account.signedInUID else { return }
        let deleted = await account.deleteAccount(proof) {
            // Stop syncing first so no pending write re-creates documents while they are deleted.
            store.disconnectCloud(clearingLocalData: false)
            // Leave (or close) the household first; throws if the owner still has members.
            try await household.prepareForAccountDeletion(uid: uid)
            guard account.signedInUID == uid else { throw CancellationError() }
            try await FirestoreKitchenSync(uid: uid).deleteAll()
            guard account.signedInUID == uid else { throw CancellationError() }
            try DishAnalysisHistory.removeOwnedHistory(uid)
        }
        if deleted {
            // Clear the local kitchen and cooking log after Firebase confirms deletion.
            usage.forgetAccount(uid)
            do {
                try KitchenScope(uid: uid).erase()
            } catch {
                account.errorMessage = String(appLocalized: "Hesap silindi ancak cihazdaki bazı dosyalar kaldı. Destekle iletişime geç.")
            }
            dismiss()
        } else if store.syncStatus == .off, account.signedInUID == uid {
            // Deletion failed after sync was stopped: resume syncing the still-existing account.
            await CloudSession.reconnect(store: store, account: account, household: household)
        }
    }
}
