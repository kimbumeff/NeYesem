import SwiftUI

// Importers/Callers: MainTabView.swift (uses SettingsView in Settings tab)
// Affected API: HouseholdViewModel, HouseholdService, BackupService
// Data Schemas: Household, HouseholdMember, MemberRole, AppBackupData
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

struct SettingsView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var inventoryViewModel: InventoryViewModel
    @EnvironmentObject var shoppingViewModel: ShoppingViewModel
    @StateObject private var backupService = BackupService()
    @StateObject private var householdViewModel: HouseholdViewModel
    @State private var showingBackupAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showingDocumentPicker = false
    @State private var isiCloudAvailable = false

    init() {
        // Initialize with shared AuthManager
        let authManager = AuthManager.shared
        _householdViewModel = StateObject(wrappedValue: HouseholdViewModel(authManager: authManager))
    }

    var body: some View {
        List {
            Section(header: Text("Hane Paylaşımı")) {
                NavigationLink(destination: HouseholdView(viewModel: householdViewModel)) {
                    Label("Hane Yönetimi", systemImage: "house.fill")
                }
                .accessibilityIdentifier("nav_household_management")

                if let household = householdViewModel.currentHousehold {
                    HStack {
                        Image(systemName: "house.fill")
                            .foregroundColor(.blue)
                        VStack(alignment: .leading) {
                            Text(household.name)
                                .font(.subheadline)
                            Text("Davet Kodu: \(household.inviteCode)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .monospaced()
                        }
                        Spacer()
                        if householdViewModel.isOwner {
                            Image(systemName: "crown.fill")
                                .foregroundColor(.yellow)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section(header: Text("Veri Yedekleme")) {
                Toggle("iCloud Yedekleme", isOn: $isiCloudAvailable)
                    .disabled(true) // Indicator only, actual availability checked in onAppear
                    .accessibilityLabel("iCloud yedekleme durumu")
                    .accessibilityHint(isiCloudAvailable ? "iCloud yedekleme mevcut" : "iCloud yedekleme mevcut değil")
                    .accessibilityIdentifier("toggle_icloud_backup")

                Button(action: {
                    performBackup()
                }) {
                    Label("Yedekle (iCloud)", systemImage: "icloud.and.arrow.up")
                }
                .disabled(!isiCloudAvailable)
                .accessibilityLabel("Yedekleme yap")
                .accessibilityHint("Veri yedeklemesi oluşturur ve iCloud'a kaydeder")
                .accessibilityIdentifier("button_backup_icloud")

                Button(action: {
                    performRestore()
                }) {
                    Label("Yükle (iCloud)", systemImage: "icloud.and.arrow.down")
                }
                .disabled(!isiCloudAvailable)
                .accessibilityLabel("Yedekten yükle")
                .accessibilityHint("iCloud'tan mevcut yedek yükler")
                .accessibilityIdentifier("button_restore_icloud")

                Button(action: {
                    exportJSONBackup()
                }) {
                    Label("JSON Dışa Aktar", systemImage: "square.and.arrow.up.on.square")
                }
                .accessibilityLabel("JSON yedeklemesi dışa aktar")
                .accessibilityHint("Verileri JSON formatında dışa aktarır")
                .accessibilityIdentifier("button_export_json")

                Button(action: {
                    showingDocumentPicker = true
                }) {
                    Label("JSON İçe Aktar", systemImage: "square.and.arrow.down.on.square")
                }
                .accessibilityLabel("JSON yedeklemesi içe aktar")
                .accessibilityHint("Dosya seçerek JSON yedeklemesi yükler")
                .accessibilityIdentifier("button_import_json")
            }

            Section(header: Text("Hakkında")) {
                Link("NeYesem Web Sitesi", destination: URL(string: "https://neyesem.app")!)
                    .accessibilityIdentifier("link_website")
                Link("Gizlilik Politikası", destination: URL(string: "https://neyesem.app/privacy")!)
                    .accessibilityIdentifier("link_privacy_policy")
                Link("Kullanım Şartları", destination: URL(string: "https://neyesem.app/terms")!)
                    .accessibilityIdentifier("link_terms_of_service")
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Ayarlar")
        .alert(isPresented: $showingBackupAlert) {
            Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("Tamam")))
        }
        .fileImporter(
            isPresented: $showingDocumentPicker,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result: result)
        }
        .onAppear {
            checkiCloudAvailability()
        }
        .accessibilityIdentifier("screen_settings")
    }

    private func checkiCloudAvailability() {
        if let _ = FileManager.default.url(forUbiquityContainerIdentifier: nil) {
            isiCloudAvailable = true
        } else {
            isiCloudAvailable = false
        }
    }

    private func performBackup() {
        // Export JSON with actual data first, then save to iCloud
        let result = backupService.exportJSONBackup(
            inventoryItems: inventoryViewModel.getAllItems(),
            shoppingItems: shoppingViewModel.getAllItems()
        )
        switch result {
        case .success(let jsonData):
            // Save to local file first
            let localFileURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("NeYesemBackup.json")
            do {
                try jsonData.write(to: localFileURL)

                // If iCloud is available, copy to iCloud
                if let iCloudURL = FileManager.default.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents") {
                    let iCloudFileURL = iCloudURL.appendingPathComponent("NeYesemBackup.json")
                    try FileManager.default.createDirectory(at: iCloudURL, withIntermediateDirectories: true, attributes: nil)

                    if FileManager.default.fileExists(atPath: iCloudFileURL.path) {
                        try FileManager.default.removeItem(at: iCloudFileURL)
                    }
                    try FileManager.default.copyItem(at: localFileURL, to: iCloudFileURL)
                    alertTitle = "Yedekleme Başarılı"
                    alertMessage = "Verileriniz iCloud'a başarıyla yedeklendi."
                } else {
                    alertTitle = "Yedekleme Başarılı"
                    alertMessage = "Veriler yerel olarak yedeklendi (iCloud mevcut değil)."
                }
            } catch {
                alertTitle = "Yedekleme Hatası"
                alertMessage = "Yedekleme sırasında bir hata oluştu: \(error.localizedDescription)"
            }
        case .failure(let error):
            alertTitle = "Yedekleme Hatası"
            alertMessage = "Yedekleme sırasında bir hata oluştu: \(error.localizedDescription)"
        }
        showingBackupAlert = true
    }

    private func performRestore() {
        backupService.restoreFromiCloud { result in
            switch result {
            case .success():
                alertTitle = "Yükleme Başarılı"
                alertMessage = "iCloud'tan yedek başarıyla yüklendi. Uygulamayı yeniden başlatmanız önerilir."
            case .failure(let error):
                alertTitle = "Yükleme Hatası"
                alertMessage = "Yedekten yükleme sırasında bir hata oluştu: \(error.localizedDescription)"
            }
            showingBackupAlert = true
        }
    }

    private func exportJSONBackup() {
        let result = backupService.exportJSONBackup(
            inventoryItems: inventoryViewModel.getAllItems(),
            shoppingItems: shoppingViewModel.getAllItems()
        )
        switch result {
        case .success(let jsonData):
            // Save to temporary file and present share sheet
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("NeYesemBackup_\(Date().timeIntervalSince1970).json")

            do {
                try jsonData.write(to: tempURL)

                // Present activity view controller
                let activityVC = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)

                // Get the current view controller to present from
                if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let rootViewController = windowScene.windows.first?.rootViewController {
                    rootViewController.present(activityVC, animated: true, completion: nil)
                }

                alertTitle = "Dışa Aktarım Başarılı"
                alertMessage = "JSON yedeklemesi oluşturuldu ve paylaşım seçenekleri gösterildi."
                showingBackupAlert = true
            } catch {
                alertTitle = "Dışa Aktarım Hatası"
                alertMessage = "JSON dosyası oluşturulurken bir hata oluştu: \(error.localizedDescription)"
                showingBackupAlert = true
            }
        case .failure(let error):
            alertTitle = "Dışa Aktarım Hatası"
            alertMessage = "JSON yedeklemesi oluşturulurken bir hata oluştu: \(error.localizedDescription)"
            showingBackupAlert = true
        }
    }

    private func handleFileImport(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let selectedURL = urls.first else {
                alertTitle = "Hata"
                alertMessage = "Dosya seçilemedi."
                showingBackupAlert = true
                return
            }

            // Start accessing the resource (needed for security-scoped resources)
            let securityStatus = selectedURL.startAccessingSecurityScopedResource()
            defer {
                if securityStatus {
                    selectedURL.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let jsonData = try Data(contentsOf: selectedURL)
                backupService.importJSONBackup(from: jsonData) { result in
                    switch result {
                    case .success():
                        // Restore to ViewModels
                        do {
                            let backupData = try JSONDecoder().decode(AppBackupData.self, from: jsonData)
                            inventoryViewModel.restoreItems(backupData.inventoryItems)
                            shoppingViewModel.restoreItems(backupData.shoppingItems)
                            alertTitle = "İçe Aktarım Başarılı"
                            alertMessage = "JSON yedeklemesi başarıyla içe aktarıldı. Uygulamayı yeniden başlatmanız önerilir."
                        } catch {
                            alertTitle = "İçe Aktarım Hatası"
                            alertMessage = "Yedek verisi işlenirken hata: \(error.localizedDescription)"
                        }
                    case .failure(let error):
                        alertTitle = "İçe Aktarım Hatası"
                        alertMessage = "JSON yedeklemesi içe aktarılırken bir hata oluştu: \(error.localizedDescription)"
                    }
                    showingBackupAlert = true
                }
            } catch {
                alertTitle = "İçe Aktarım Hatası"
                alertMessage = "Seçilen dosya okunurken bir hata oluştu: \(error.localizedDescription)"
                showingBackupAlert = true
            }
        case .failure(let error):
            alertTitle = "Dosya Seçme Hatası"
            alertMessage = "Dosya seçilirken bir hata oluştu: \(error.localizedDescription)"
            showingBackupAlert = true
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            SettingsView()
        }
    }
}