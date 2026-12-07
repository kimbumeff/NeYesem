import SwiftUI

/// Email + password sign-in, account creation and password reset in one sheet.
struct EmailSignInSheet: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case signIn = "Giriş yap"
        case create = "Hesap oluştur"
        var id: Self { self }
    }

    private enum Field { case email, password }

    @Environment(AccountService.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var resetSentTo: String?
    @FocusState private var focus: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("İşlem", selection: $mode) {
                        ForEach(Mode.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    TextField("E-posta", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                        .accessibilityIdentifier("email_field")
                    SecureField("Şifre", text: $password)
                        .textContentType(mode == .create ? .newPassword : .password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .accessibilityIdentifier("password_field")
                } footer: {
                    if mode == .create {
                        Text("En az \(AccountService.minimumPasswordLength) karakter. Adresini doğrulaman için bir e-posta göndereceğiz.")
                    }
                }
                if let message = account.errorMessage {
                    Section { Text(message).foregroundStyle(Color.tomato) }
                }
                if let resetSentTo {
                    Section { Text("Şifre sıfırlama bağlantısı \(resetSentTo) adresine gönderildi.").foregroundStyle(.secondary) }
                }
                Section {
                    Button(action: submit) {
                        HStack {
                            Spacer()
                            if account.isWorking { ProgressView() } else { Text(LocalizedStringKey(mode.rawValue)).bold() }
                            Spacer()
                        }
                    }
                    .disabled(email.isEmpty || password.isEmpty || account.isWorking)
                    .accessibilityIdentifier("email_submit")
                    if mode == .signIn {
                        Button("Şifremi unuttum") {
                            Task {
                                let target = email.trimmingCharacters(in: .whitespacesAndNewlines)
                                if await account.sendPasswordReset(email: target) { resetSentTo = target }
                            }
                        }
                        .disabled(account.isWorking)
                    }
                }
            }
            .navigationTitle("E-posta ile devam et")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
            .onChange(of: mode) { account.errorMessage = nil; resetSentTo = nil }
            .onChange(of: account.signedInUID) { _, uid in if uid != nil { dismiss() } }
            .onAppear { account.errorMessage = nil; focus = .email }
            .onDisappear { account.errorMessage = nil }
        }
        .interactiveDismissDisabled(account.isWorking)
    }

    private func submit() {
        guard !account.isWorking else { return }
        account.errorMessage = nil
        Task { await account.signIn(email: email, password: password, isNewAccount: mode == .create) }
    }
}

/// "Google ile devam et" button in the style of the Apple button next to it.
struct GoogleSignInButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text("G").font(.title3.weight(.bold))
                Text("Google ile devam et").font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(.primary)
            .background(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.5)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sign_in_google")
    }
}
