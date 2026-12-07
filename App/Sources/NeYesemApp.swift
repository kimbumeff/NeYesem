import SwiftUI

@main
struct NeYesemApp: App {
    @State private var store = KitchenStore.makeDefault()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}

enum AppTab: Hashable {
    case home, recipes, add, inventory, shopping
}

struct RootView: View {
    @Environment(KitchenStore.self) private var store
    @State private var selection: AppTab = .home
    @State private var isAddSheetPresented = false

    /// The middle "+" tab opens a sheet instead of switching tabs.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selection },
            set: { newValue in
                if newValue == .add {
                    isAddSheetPresented = true
                } else {
                    selection = newValue
                }
            }
        )
    }

    var body: some View {
        TabView(selection: tabSelection) {
            HomeView(onAddTapped: { isAddSheetPresented = true }, onShowRecipes: { selection = .recipes })
                .tabItem { Label("Ana Sayfa", systemImage: "house.fill") }
                .tag(AppTab.home)

            RecipeBrowserView()
                .tabItem { Label("Tarifler", systemImage: "book.fill") }
                .tag(AppTab.recipes)

            Color.clear
                .tabItem { Label("Ekle", systemImage: "plus.circle.fill") }
                .tag(AppTab.add)

            InventoryView(onAddTapped: { isAddSheetPresented = true })
                .tabItem { Label("Dolabım", systemImage: "refrigerator.fill") }
                .tag(AppTab.inventory)

            ShoppingView()
                .tabItem { Label("Alışveriş", systemImage: "cart.fill") }
                .tag(AppTab.shopping)
        }
        .sheet(isPresented: $isAddSheetPresented) {
            AddItemSheet()
        }
        .alert(
            "Bir sorun oluştu",
            isPresented: Binding(get: { store.userMessage != nil }, set: { if !$0 { store.userMessage = nil } }),
            actions: { Button("Tamam", role: .cancel) {} },
            message: { Text(store.userMessage ?? "") }
        )
    }
}
