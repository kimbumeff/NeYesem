import SwiftUI
import FirebaseAuth

// Importers/Callers: NeYesemApp.swift (uses MainTabView as root view)
// Affected API: SettingsView, AuthManager, InventoryViewModel, ScanViewModel, RecipesViewModel, AIChefViewModel, MealPlanViewModel
// Data Schemas: None (view composition)
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

struct MainTabView: View {
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var inventoryViewModel: InventoryViewModel
    @StateObject private var scanViewModel: ScanViewModel
    @StateObject private var recipesViewModel: RecipesViewModel
    @StateObject private var aiChefViewModel: AIChefViewModel
    @StateObject private var mealPlanViewModel: MealPlanViewModel
    @State private var selectedTab = 0

    init() {
        // Create shared AuthManager instance
        let authManager = AuthManager.shared
        // Initialize ViewModels with shared authManager
        _inventoryViewModel = StateObject(wrappedValue: InventoryViewModel(authManager: authManager))
        _scanViewModel = StateObject(wrappedValue: ScanViewModel(authManager: authManager))
        _recipesViewModel = StateObject(wrappedValue: RecipesViewModel(inventoryViewModel: inventoryViewModel))
        _aiChefViewModel = StateObject(wrappedValue: AIChefViewModel())
        _mealPlanViewModel = StateObject(wrappedValue: MealPlanViewModel(authManager: authManager))
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            // Home Tab
            HomeView()
                .tabItem {
                    Label("Ana Sayfa", systemImage: "house.fill")
                }
                .tag(0)
                .accessibilityIdentifier("tab_home")

            // Inventory Tab
            InventoryView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .tabItem {
                    Label("Dolabım", systemImage: "archivebox.fill")
                }
                .tag(1)
                .accessibilityIdentifier("tab_inventory")

            // Scan Tab
            ScanView()
                .environmentObject(authManager)
                .tabItem {
                    Label("Tarama", systemImage: "camera.fill")
                }
                .tag(2)
                .accessibilityIdentifier("tab_scan")

            // Recipes Tab
            RecipesView(inventoryViewModel: inventoryViewModel)
                .environmentObject(inventoryViewModel)
                .tabItem {
                    Label("Tarifler", systemImage: "book.fill")
                }
                .tag(3)
                .accessibilityIdentifier("tab_recipes")

            // AI Chef Tab
            AIChefView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .environmentObject(aiChefViewModel)
                .tabItem {
                    Label("AI Şef", systemImage: "wand.and.stars")
                }
                .tag(4)
                .accessibilityIdentifier("tab_chef")

            // Meal Plan Tab
            MealPlanView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .environmentObject(recipesViewModel)
                .environmentObject(mealPlanViewModel)
                .tabItem {
                    Label("Yemek Planı", systemImage: "calendar.badge.clock")
                }
                .tag(5)
                .accessibilityIdentifier("tab_meal_plan")

            // Settings Tab
            NavigationView {
                SettingsView()
                    .environmentObject(authManager)
            }
                .tabItem {
                    Label("Ayarlar", systemImage: "gearshape.fill")
                }
                .tag(6)
                .accessibilityIdentifier("tab_settings")
        }
        .accentColor(AppColor.primary)
        .onAppear {
            // Setup appearance
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(AppColor.background)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance

            // Set up AI Chef dependencies
            aiChefViewModel.setDependencies(authManager: authManager, inventoryViewModel: inventoryViewModel)
        }
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View {
        MainTabView()
            .environmentObject(AuthManager.shared)
    }
}