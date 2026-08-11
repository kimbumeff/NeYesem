// Importers/Callers: MainTabView.swift (Home tab calls HomeView), Features/Scan/ScanView.swift, Features/Inventory/InventoryView.swift (Quick action buttons reference HomeView)
// Affected API: SwiftUI, FirebaseAuth, FirebaseFirestore, Combine
// Data Schemas: InventoryItem
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import SwiftUI

struct HomeView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var inventoryViewModel: InventoryViewModel
    @State private var showingAddItem = false
    @State private var showingScan = false
    @State private var showingShopping = false
    @State private var showingRecipes = false
    @State private var showingSettings = false
    @State private var showContent = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: AppSpacing.large) {
                    // Welcome Header
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Text("Merhaba, \(authManager.currentUser?.displayName?.components(separatedBy: " ").first ?? "Kullanıcı") 👋")
                            .font(AppFont.title2)
                            .fontWeight(.bold)
                            .foregroundColor(AppColor.label)
                            .accessibilityAddTraits(.isHeader)

                        Text("NeYesem'e hoş geldiniz! Bugün ne pişireceksiniz?")
                            .font(AppFont.subheadline)
                            .foregroundColor(AppColor.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .opacity(showContent ? 1.0 : 0.0)
                    .offset(y: showContent ? 0 : 20)
                    .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.1), value: showContent)

                    // Expiring items alert
                    if !expiringItems.isEmpty {
                        VStack(alignment: .leading, spacing: AppSpacing.medium) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(AppColor.quaternary)
                                Text("Yakında Bitecek Ürünler")
                                    .font(AppFont.headline)
                                    .foregroundColor(AppColor.quaternary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Yakında bitecek \(expiringItems.count) ürün var")

                            ForEach(expiringItems.prefix(3)) { item in
                                ExpiringItemRow(item: item)
                            }
                        }
                        .padding()
                        .background(AppColor.quaternary.opacity(0.1))
                        .cornerRadius(AppRadius.large)
                        .padding(.horizontal)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Quick Actions
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("Hızlı İşlemler")
                            .font(AppFont.headline)
                            .foregroundColor(AppColor.label)
                            .padding(.horizontal)
                            .accessibilityAddTraits(.isHeader)

                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: AppSpacing.medium) {
                            QuickActionButton(
                                title: "Tarama",
                                icon: "camera.fill",
                                color: AppColor.primary,
                                action: { showingScan = true }
                            )
                            .accessibilityIdentifier("button_quick_scan")

                            QuickActionButton(
                                title: "Envanter",
                                icon: "archivebox.fill",
                                color: AppColor.secondary,
                                action: { showingAddItem = true }
                            )
                            .accessibilityIdentifier("button_quick_inventory")

                            QuickActionButton(
                                title: "Tarifler",
                                icon: "book.fill",
                                color: AppColor.tertiary,
                                action: { showingRecipes = true }
                            )
                            .accessibilityIdentifier("button_quick_recipes")

                            QuickActionButton(
                                title: "Alışveriş",
                                icon: "cart.fill",
                                color: AppColor.quaternary,
                                action: { showingShopping = true }
                            )
                            .accessibilityIdentifier("button_quick_shopping")
                        }
                        .padding(.horizontal)
                    }
                    .opacity(showContent ? 1.0 : 0.0)
                    .offset(y: showContent ? 0 : 20)
                    .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.2), value: showContent)

                    // Inventory Summary
                    if !inventoryViewModel.items.isEmpty {
                        VStack(alignment: .leading, spacing: AppSpacing.medium) {
                            HStack {
                                Text("Dolabınız")
                                    .font(AppFont.headline)
                                    .foregroundColor(AppColor.label)
                                Spacer()
                                Text("\(inventoryViewModel.items.count) ürün")
                                    .font(AppFont.caption1)
                                    .foregroundColor(AppColor.secondaryLabel)
                            }
                            .padding(.horizontal)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Dolabınızda \(inventoryViewModel.items.count) ürün var")

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: AppSpacing.medium) {
                                    ForEach(inventoryViewModel.items.prefix(5)) { item in
                                        InventoryItemCard(item: item)
                                            .accessibilityIdentifier("card_home_inventory_\(item.id.uuidString.prefix(8))")
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        .opacity(showContent ? 1.0 : 0.0)
                        .offset(y: showContent ? 0 : 20)
                        .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.3), value: showContent)
                    }

                    // AI Chef suggestion
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        HStack {
                            Image(systemName: "wand.and.stars")
                                .foregroundColor(AppColor.primary)
                            Text("AI Chef Önerisi")
                                .font(AppFont.headline)
                                .foregroundColor(AppColor.label)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("AI Şef önerisi bölüm")

                        Text("Malzemelerinize göre kişiselleştirilmiş tarifler için AI Şef sekmesine gidin.")
                            .font(AppFont.body)
                            .foregroundColor(AppColor.secondaryLabel)

                        Button(action: {
                            showingRecipes = true
                        }) {
                            Text("Tarifler Sekmesine Git")
                                .font(AppFont.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(AppColor.primary)
                                .cornerRadius(AppRadius.medium)
                        }
                        .accessibilityLabel("Tarifler sekmesine git")
                        .accessibilityIdentifier("button_go_to_recipes")
                    }
                    .padding()
                    .background(AppColor.background)
                    .cornerRadius(AppRadius.large)
                    .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
                    .padding(.horizontal)
                    .opacity(showContent ? 1.0 : 0.0)
                    .offset(y: showContent ? 0 : 20)
                    .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.4), value: showContent)

                    Spacer(minLength: AppSpacing.xxLarge)
                }
                .padding(.vertical)
            }
            .background(AppColor.background)
            .navigationTitle("NeYesem")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingSettings = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(AppFont.title3)
                            .foregroundColor(AppColor.primary)
                            .accessibilityLabel("Ayarlar")
                            .accessibilityIdentifier("button_home_settings")
                    }
                }
            }
            .sheet(isPresented: $showingAddItem) {
                AddItemView { item in
                    inventoryViewModel.addItem(item)
                }
                .environmentObject(authManager)
            }
            .sheet(isPresented: $showingScan) {
                ScanView()
                    .environmentObject(authManager)
            }
            .sheet(isPresented: $showingShopping) {
                ShoppingView(authManager: authManager)
            }
            .sheet(isPresented: $showingRecipes) {
                RecipesView(inventoryViewModel: inventoryViewModel)
                    .environmentObject(inventoryViewModel)
            }
            .sheet(isPresented: $showingSettings) {
                NavigationView {
                    SettingsView()
                        .environmentObject(authManager)
                }
            }
            .onAppear {
                UIAccessibility.post(notification: .screenChanged, argument: nil)
                withAnimation(.spring(response: 0.5, dampingFactor: 0.6)) {
                    showContent = true
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(AppColor.primary)
        .accessibilityIdentifier("screen_home")
    }

    private var expiringItems: [InventoryItem] {
        let now = Date()
        let threeDaysLater = now.addingTimeInterval(3 * 24 * 60 * 60)
        return inventoryViewModel.items
            .filter { $0.expiryDate != nil && $0.expiryDate! >= now && $0.expiryDate! <= threeDaysLater }
            .sorted { ($0.expiryDate ?? Date.distantFuture) < ($1.expiryDate ?? Date.distantFuture) }
    }
}

// MARK: - Quick Action Button
struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.small) {
                Image(systemName: icon)
                    .font(AppFont.title2)
                    .foregroundColor(.white)
                    .frame(width: 50, height: 50)
                    .background(color)
                    .cornerRadius(AppRadius.medium)
                    .shadow(color: color.opacity(0.3), radius: 4, x: 0, y: 2)

                Text(title)
                    .font(AppFont.body)
                    .fontWeight(.medium)
                    .foregroundColor(AppColor.label)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.medium)
            .background(AppColor.background)
            .cornerRadius(AppRadius.medium)
            .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(title)
        .accessibilityHint("\(title) için hızlı işlem")
    }
}

// MARK: - Expiring Item Row
struct ExpiringItemRow: View {
    let item: InventoryItem

    var body: some View {
        HStack {
            Image(systemName: "shippingbox.fill")
                .foregroundColor(AppColor.secondary)
                .font(AppFont.body)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(AppFont.subheadline)
                    .foregroundColor(AppColor.label)

                if let expiryDate = item.expiryDate {
                    Text("Son kullanma: \(expiryDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.quaternary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(AppFont.caption1)
                .foregroundColor(AppColor.tertiaryLabel)
                .accessibilityHidden(true)
        }
        .padding(.vertical, AppSpacing.xSmall)
    }
}

// MARK: - Inventory Item Card
struct InventoryItemCard: View {
    let item: InventoryItem

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            CategoryIcon(category: item.category)
                .font(.system(size: 24))
                .foregroundColor(.primary)
                .frame(width: 48, height: 48)
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.small)
                .accessibilityHidden(true)

            Text(item.displayName)
                .font(AppFont.caption1)
                .fontWeight(.medium)
                .foregroundColor(AppColor.label)
                .lineLimit(1)

            if let quantity = item.quantity, let unit = item.unit {
                Text("\(Int(quantity)) \(unit)")
                    .font(AppFont.caption2)
                    .foregroundColor(AppColor.secondaryLabel)
            }
        }
        .frame(width: 100)
        .padding(AppSpacing.small)
        .background(AppColor.background)
        .cornerRadius(AppRadius.medium)
        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}