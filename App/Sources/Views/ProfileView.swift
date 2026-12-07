import NeYesemCore
import SwiftUI

struct ProfileView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var newDisliked = ""

    var body: some View {
        NavigationStack {
            Form {
                AccountSection()

                PremiumStatusView()

                Section {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        Toggle(allergen.displayName, isOn: Binding(
                            get: { store.preferences.allergies.contains(allergen) },
                            set: { store.setAllergy(allergen, enabled: $0) }
                        ))
                    }
                } header: {
                    Text("Alerjilerim")
                } footer: {
                    Text("Seçtiğin alerjenleri içeren tarifler gösterilmez. Bu kontrol malzeme listesine göre yapılır; etiketleri yine de kontrol et. Alerji seçimin sağlık bilgisi sayılabilir; yalnızca tarifleri filtrelemek için kullanılır, giriş yaptıysan hesabınla eşitlenir ve istediğin an kaldırabilirsin. Seçim yaparak bu kullanıma açık rıza vermiş olursun.")
                }

                Section {
                    ForEach(store.preferences.dislikedIngredients, id: \.self) { name in
                        Text(TextNormalizer.capitalizedTurkish(name))
                    }
                    .onDelete { offsets in
                        offsets.map { store.preferences.dislikedIngredients[$0] }.forEach(store.removeDisliked)
                    }
                    HStack {
                        TextField("Ör. patlıcan", text: $newDisliked)
                            .onSubmit(addDisliked)
                        Button("Ekle", action: addDisliked)
                            .disabled(newDisliked.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Sevmediğim malzemeler")
                } footer: {
                    Text("Tarifler ekranındaki filtreden \"Sevmediklerimi çıkar\" seçeneğiyle gizleyebilirsin.")
                }

                Section {
                    NavigationLink {
                        HouseholdView()
                    } label: {
                        Label("Evim", systemImage: "house")
                    }
                    .accessibilityIdentifier("profile_household")
                    NavigationLink {
                        ReminderSettingsView()
                    } label: {
                        Label("Bildirimler", systemImage: "bell")
                    }
                    .accessibilityIdentifier("profile_reminders")
                }

                Section("Hakkında") {
                    LabeledContent("Sürüm", value: Bundle.main.appVersion)
                    Link(destination: PremiumConfig.privacyURL) {
                        Label("Gizlilik Politikası", systemImage: "hand.raised")
                    }
                    Link(destination: PremiumConfig.termsURL) {
                        Label("Kullanım Koşulları", systemImage: "doc.text")
                    }
                }
            }
            .paperBackground()
            .navigationTitle("Profil")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
    }

    private func addDisliked() {
        store.addDisliked(newDisliked)
        newDisliked = ""
    }
}

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }
}
