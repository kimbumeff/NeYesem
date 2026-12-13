import SwiftUI

/// "Evim": share the pantry and shopping list with the people you live with. Pushed from Profile
/// (inside its NavigationStack). Requires sign-in, since the shared kitchen lives in the cloud.
struct HouseholdView: View {
    @Environment(AccountService.self) private var account
    @Environment(HouseholdService.self) private var household

    var body: some View {
        content
            .navigationTitle("Evim")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if household.isWorking {
                    ToolbarItem(placement: .topBarTrailing) { ProgressView() }
                }
            }
            .alert(
                "Bir sorun oluştu",
                isPresented: Binding(
                    get: { household.errorMessage != nil },
                    set: { if !$0 { household.errorMessage = nil } }
                ),
                actions: { Button("Tamam", role: .cancel) {} },
                message: { Text(household.errorMessage ?? "") }
            )
            .alert(
                "Evim",
                isPresented: Binding(
                    get: { household.notice != nil && household.errorMessage == nil },
                    set: { if !$0 { household.notice = nil } }
                ),
                actions: { Button("Tamam", role: .cancel) {} },
                message: { Text(household.notice ?? "") }
            )
    }

    @ViewBuilder
    private var content: some View {
        switch account.state {
        case .unavailable:
            unavailableView
        case .signedOut:
            centered {
                FolioEmptyBlock(
                    title: String(appLocalized: "Önce giriş yap"),
                    message: String(appLocalized: "Evini paylaşmak için Profil'deki Hesap bölümünden Apple ile giriş yap. Böylece dolabın ve alışveriş listen evdekilerle anında eşitlenir.")
                )
            }
        case let .signedIn(user):
            signedInContent(user)
        }
    }

    @ViewBuilder
    private func signedInContent(_ user: AccountUser) -> some View {
        switch household.state {
        case .unavailable:
            unavailableView
        case .loading:
            centered {
                LoadingLine(text: String(appLocalized: "Ev bilgilerin yükleniyor…"))
                    .padding(.vertical, Space.s6)
            }
        case let .failed(message):
            centered {
                FolioEmptyBlock(
                    title: String(appLocalized: "Bağlanamadık"),
                    message: message,
                    kicker: String(appLocalized: "Bir sorun oluştu"),
                    kickerColor: .accent,
                    actionTitle: String(appLocalized: "Tekrar dene"),
                    action: { household.retry() }
                )
            }
        case .none:
            HouseholdSetupView(suggestedName: user.displayName ?? "")
        case let .member(info):
            HouseholdDetailView(info: info)
        }
    }

    private var unavailableView: some View {
        centered {
            FolioEmptyBlock(
                title: String(appLocalized: "Evim bu sürümde kapalı"),
                message: String(appLocalized: "Ev paylaşımı bulut hesabı gerektiriyor. Bu sürümde verilerin yalnızca bu cihazda.")
            )
        }
    }

    private func centered<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .screenMargin()
                .padding(.top, Space.s4)
        }
        .readableContentWidth()
        .paperBackground()
    }
}
