import SwiftUI

/// Email + password sign-in, account creation and password reset in one sheet.
struct EmailSignInSheet: View {
    private enum Mode: CaseIterable, Identifiable {
        case signIn, create
        var title: String {
            switch self {
            case .signIn: String(appLocalized: "Giriş yap")
            case .create: String(appLocalized: "Hesap oluştur")
            }
        }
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
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s5) {
                    ChoiceSegments(selection: $mode, identifier: "email_mode") { $0.title }
                    fields
                    messages
                    actions
                }
                .screenMargin()
                .padding(.vertical, Space.s4)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.raised.ignoresSafeArea())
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
        .presentationBackground(Color.raised)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(account.isWorking)
    }

    /// Labelled fields on `paper` (they stand off the `raised` sheet), SYSTEM.md §5.13 / §5.16.
    private var fields: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("E-posta")
                    .fontWeight(.semibold)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.ink)
                    .accessibilityHidden(true)
                TextField("E-posta", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .password }
                    .typeStyle(.body)
                    .folioField(isFocused: focus == .email, fill: .paper)
                    .accessibilityIdentifier("email_field")
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Şifre")
                    .fontWeight(.semibold)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.ink)
                    .accessibilityHidden(true)
                SecureField("Şifre", text: $password)
                    .textContentType(mode == .create ? .newPassword : .password)
                    .focused($focus, equals: .password)
                    .submitLabel(.go)
                    .onSubmit(submit)
                    .typeStyle(.body)
                    .folioField(isFocused: focus == .password, fill: .paper)
                    .accessibilityIdentifier("password_field")
                if mode == .create {
                    Text("En az \(AccountService.minimumPasswordLength) karakter. Adresini doğrulaman için bir e-posta göndereceğiz.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var messages: some View {
        if let message = account.errorMessage {
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Image(systemName: "exclamationmark.circle")
                    .accessibilityHidden(true)
                Text(message)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .typeStyle(.footnote)
            .foregroundStyle(Color.accent)
        }
        if let resetSentTo {
            Text("Şifre sıfırlama bağlantısı \(resetSentTo) adresine gönderildi.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Button(action: submit) {
                Text(verbatim: mode.title)
            }
            .buttonStyle(PrimaryButtonStyle(isLoading: account.isWorking))
            .disabled(email.isEmpty || password.isEmpty || account.isWorking)
            .accessibilityIdentifier("email_submit")
            if mode == .signIn {
                Button("Şifremi unuttum") {
                    Task {
                        let target = email.trimmingCharacters(in: .whitespacesAndNewlines)
                        if await account.sendPasswordReset(email: target) { resetSentTo = target }
                    }
                }
                .buttonStyle(TextButtonStyle())
                .disabled(account.isWorking)
            }
        }
    }

    private func submit() {
        guard !account.isWorking else { return }
        account.errorMessage = nil
        Task { await account.signIn(email: email, password: password, isNewAccount: mode == .create) }
    }
}

/// "Google ile devam et": a Secondary (ink outline) button under the system Apple button.
/// The Apple button itself stays the system `SignInWithAppleButton` (HIG).
struct GoogleSignInButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s2) {
                Text(verbatim: "G")
                    .typeStyle(.numeralS)
                    .accessibilityHidden(true)
                Text("Google ile devam et")
            }
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("sign_in_google")
    }
}
