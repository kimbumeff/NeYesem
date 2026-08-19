import SwiftUI
import FirebaseAuth

// Importers/Callers: NeYesemApp.swift (uses MainTabView as root view)
// Affected API: SettingsView, AuthManager, InventoryViewModel, ScanViewModel, RecipesViewModel, AIChefViewModel, MealPlanViewModel, ShoppingViewModel
// Data Schemas: None (view composition)

struct MainTabView: View {
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var inventoryViewModel: InventoryViewModel
    @StateObject private var shoppingViewModel: ShoppingViewModel
    @StateObject private var scanViewModel: ScanViewModel
    @StateObject private var recipesViewModel: RecipesViewModel
    @StateObject private var aiChefViewModel: AIChefViewModel
    @StateObject private var mealPlanViewModel: MealPlanViewModel
    @State private var selectedTab = 0

    init() {
        let authManager = AuthManager.shared
        _inventoryViewModel = StateObject(wrappedValue: InventoryViewModel(authManager: authManager))
        _shoppingViewModel = StateObject(wrappedValue: ShoppingViewModel(authManager: authManager))
        _scanViewModel = StateObject(wrappedValue: ScanViewModel(authManager: authManager))
        _recipesViewModel = StateObject(wrappedValue: RecipesViewModel(inventoryViewModel: inventoryViewModel))
        _aiChefViewModel = StateObject(wrappedValue: AIChefViewModel())
        _mealPlanViewModel = StateObject(wrappedValue: MealPlanViewModel(authManager: authManager))
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Ana Sayfa", systemImage: "house.fill")
                }
                .tag(0)
                .accessibilityIdentifier("tab_home")

            InventoryView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .tabItem {
                    Label("Dolabim", systemImage: "archivebox.fill")
                }
                .tag(1)
                .accessibilityIdentifier("tab_inventory")

            ScanView()
                .environmentObject(authManager)
                .tabItem {
                    Label("Tarama", systemImage: "camera.fill")
                }
                .tag(2)
                .accessibilityIdentifier("tab_scan")

            RecipesView(inventoryViewModel: inventoryViewModel)
                .environmentObject(inventoryViewModel)
                .tabItem {
                    Label("Tarifler", systemImage: "book.fill")
                }
                .tag(3)
                .accessibilityIdentifier("tab_recipes")

            AIChefView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .environmentObject(aiChefViewModel)
                .tabItem {
                    Label("AI Sef", systemImage: "wand.and.stars")
                }
                .tag(4)
                .accessibilityIdentifier("tab_chef")

            MealPlanView()
                .environmentObject(inventoryViewModel)
                .environmentObject(authManager)
                .environmentObject(recipesViewModel)
                .environmentObject(mealPlanViewModel)
                .tabItem {
                    Label("Yemek Plani", systemImage: "calendar.badge.clock")
                }
                .tag(5)
                .accessibilityIdentifier("tab_meal_plan")

            NavigationView {
                SettingsView()
                    .environmentObject(authManager)
                    .environmentObject(inventoryViewModel)
                    .environmentObject(shoppingViewModel)
            }
                .tabItem {
                    Label("Ayarlar", systemImage: "gearshape.fill")
                }
                .tag(6)
                .accessibilityIdentifier("tab_settings")
        }
        .accentColor(AppColor.primary)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(AppColor.background)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance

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