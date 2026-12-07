import AuthenticationServices
import SwiftUI

/// Profile section for the optional account: Apple / Google / email sign-in, sync status,
/// sign-out, deletion.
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
            switch account.state {
            case .unavailable:
                LabeledContent("Verilerin", value: "Bu cihazda saklanıyor")
            case .signedOut:
                signedOutContent
            case let .signedIn(user):
                signedInContent(user)
            }
        } header: {
            // Presentations hang off the header: modifiers on a Section would be copied to every row.
            Text("Hesap")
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
        } footer: {
            footer
        }
        .disabled(account.isWorking)
    }

    private var signOutMessage: String {
        store.syncStatus == .on
            ? "Verilerin hesabında kalır ve bu cihazdan kaldırılır. Tekrar giriş yapınca geri gelir."
            : "Senkron tamamlanmadığı için verilerin bu cihazda kalacak."
    }

    private var signedOutContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Giriş yaparsan dolabın, alışveriş listen ve tercihlerin hesabına yedeklenir; telefon değiştirsen de kaybolmaz.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                Label("E-posta ile devam et", systemImage: "envelope")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("sign_in_email")
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func signedInContent(_ user: AccountUser) -> some View {
        LabeledContent("Giriş", value: user.email ?? user.displayName ?? "Hesap")
        HStack {
            Text("Senkron")
            Spacer()
            syncLabel
        }
        if store.syncStatus == .failed {
            Button("Senkronu yeniden dene") {
                Task { await CloudSession.reconnect(store: store, account: account, household: household) }
            }
        }
        Button("Çıkış yap") { isConfirmingSignOut = true }
        Button("Hesabı sil", role: .destructive) { isConfirmingDeletion = true }
    }

    @ViewBuilder
    private var syncLabel: some View {
        switch store.syncStatus {
        case .on:
            Label("Açık", systemImage: "checkmark.icloud").foregroundStyle(Color.olive)
        case .connecting:
            HStack(spacing: 6) { ProgressView(); Text("Bağlanıyor") }.foregroundStyle(.secondary)
        case .failed:
            Label("Sorun var", systemImage: "exclamationmark.icloud").foregroundStyle(Color.tomato)
        case .off:
            Text("Kapalı").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var footer: some View {
        switch account.state {
        case .unavailable:
            Text("Bu sürümde hesap ve bulut yedekleme kapalı.")
        case .signedOut:
            Text("Giriş isteğe bağlı. Girmezsen her şey bu cihazda kalır.")
        case .signedIn:
            Text("Değişiklikler internet yokken de kaydedilir, bağlantı gelince eşitlenir.")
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
    @State private var password = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Label("Bu işlem geri alınamaz", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(Color.tomato)
                Text("Hesabın ve buluttaki tüm verilerin (dolabın, alışveriş listen, alerji ve tercihlerin) kalıcı olarak silinir. \(verifyHint)")
                    .foregroundStyle(.secondary)
                if let message = account.errorMessage {
                    Text(message).font(.footnote).foregroundStyle(Color.tomato)
                }
                Spacer()
                if account.isWorking {
                    ProgressView("Siliniyor…").frame(maxWidth: .infinity)
                } else {
                    verifyButton
                }
            }
            .padding()
            .navigationTitle("Hesabı sil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }.disabled(account.isWorking)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(account.isWorking)
        .onDisappear { account.errorMessage = nil }
    }

    private var verifyHint: String {
        switch account.signInProvider {
        case .apple: "Devam etmek için Apple ile kimliğini doğrula."
        case .google: "Devam etmek için Google ile kimliğini doğrula."
        case .email: "Devam etmek için şifreni yaz."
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
                .textFieldStyle(.roundedBorder)
            Button(role: .destructive) {
                Task { await delete(.password(password)) }
            } label: {
                Text("Hesabı kalıcı olarak sil").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.tomato)
            .disabled(password.isEmpty)
        }
    }

    private func delete(_ proof: Reauthentication) async {
        guard let uid = account.signedInUID else { return }
        let deleted = await account.deleteAccount(proof) {
            // Stop syncing first so no pending write re-creates documents while they are deleted.
            store.disconnectCloud(clearingLocalData: false)
            // Leave (or close) the household first; throws if the owner still has members.
            try await household.prepareForAccountDeletion()
            try await FirestoreKitchenSync(uid: uid).deleteAll()
        }
        if deleted {
            // "Kalıcı olarak silinir" includes this device's copy.
            store.clearLocalData()
            dismiss()
        } else if store.syncStatus == .off, account.signedInUID == uid {
            // Deletion failed after sync was stopped: resume syncing the still-existing account.
            await CloudSession.reconnect(store: store, account: account, household: household)
        }
    }
}
