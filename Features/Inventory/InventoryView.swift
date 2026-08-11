// Importers/Callers: MainTabView.swift (Inventory tab calls InventoryView), HomeView.swift (Quick action button for Inventory)
// Affected API: SwiftUI, FirebaseFirestore, Speech, AVFoundation, Vision
// Data Schemas: InventoryItem, StorageLocation, ItemSource, OwnerType
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et.

import SwiftUI
import FirebaseFirestore
import Speech
import AVFoundation
import Vision

struct InventoryView: View {
    @EnvironmentObject var viewModel: InventoryViewModel
    @EnvironmentObject var authManager: AuthManager
    @State private var showingAddItem = false
    @State private var showingItemDetail = false
    @State private var selectedItem: InventoryItem?
    @State private var filterLocation: StorageLocation? = nil // nil means no filter
    @State private var searchText = ""

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                SearchField
                Divider()
                    .background(AppColor.separator)
                    .padding(.horizontal)
                FilterPicker
                Divider()
                    .background(AppColor.separator)
                    .padding(.horizontal)
                ItemList
                    .animation(.easeInOut(duration: 0.3), value: viewModel.items)
            }
            .navigationTitle("Dolabım")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(AppColor.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingAddItem = true }) {
                        Image(systemName: "plus")
                            .font(AppFont.title3)
                            .foregroundColor(AppColor.primary)
                    }
                    .accessibilityLabel("Yeni ürün ekle")
                    .accessibilityIdentifier("button_add_item")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        viewModel.enablePersistence()
                    }) {
                        Image(systemName: "sparkles")
                            .font(AppFont.title3)
                            .foregroundColor(AppColor.primary)
                    }
                    .help("Çevrimdışı persistence'i etkinleştir")
                    .accessibilityLabel("Çevrimdışı veri deposunu etkinleştir")
                    .accessibilityHint("Uygulamayı çevrimdışı kullanmak için veri yerel olarak saklar")
                    .accessibilityIdentifier("button_enable_offline")
                }
            }
            .sheet(isPresented: $showingAddItem) {
                // Use the external AddItemView
                AddItemView { item in
                    viewModel.addItem(item)
                }
                // The AddItemView will get the authManager from the environment
                .environmentObject(authManager)
                .transition(.move(edge: .bottom))
            }
            .sheet(isPresented: $showingItemDetail) {
                if let item = selectedItem {
                    InventoryItemDetailView(item: item)
                }
            }
            .accentColor(AppColor.primary)
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accessibilityIdentifier("screen_inventory")
    }

    private var SearchField: some View {
        TextField("İsim, marka, kategori, barkod ile ara", text: $searchText)
            .font(AppFont.body)
            .padding(.vertical, AppSpacing.xSmall)
            .padding(.horizontal, AppSpacing.medium)
            .background(AppColor.secondaryBackground)
            .cornerRadius(AppRadius.medium)
            .padding(.horizontal)
            .accessibilityLabel("İsim, marka, kategori, barkod ile ara")
            .accessibilityPlaceholder("İsim, marka, kategori, barkod ile ara")
            .accessibilityIdentifier("searchfield_inventory")
    }

    private var FilterPicker: some View {
        Picker("Depolama Yer Filtresi", selection: $filterLocation) {
            Text("Hepsi").tag(Optional<StorageLocation>.none)
                .accessibilityLabel("Hepsi")
            ForEach(StorageLocation.allCases, id: \.self) { location in
                Text(location.rawValue.capitalized)
                    .tag(Optional(location))
                    .accessibilityLabel("\(location.rawValue.capitalized) depolama yeri filtresi")
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)
        .labelsHidden()
        .accessibilityLabel("Depolama yeri filtresi")
        .accessibilityIdentifier("picker_storage_filter")
    }

    private var ItemList: some View {
        List {
            if filteredItems.isEmpty {
                emptyStateView
                    .animation(.easeInOut(duration: 0.3), value: filteredItems.isEmpty)
            } else {
                ForEach(filteredItems) { item in
                    Button(action: {
                        selectedItem = item
                        showingItemDetail = true
                    }) {
                        InventoryItemRow(item: item)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .listRowSeparator(.hidden)
                    .accessibilityIdentifier("row_inventory_item_\(item.id.uuidString.prefix(8))")
                }
                .onDelete(perform: deleteItems)
            }
        }
        .listStyle(InsetGroupedListStyle())
        .accessibilityIdentifier("list_inventory_items")
    }

    private func deleteItems(at offsets: IndexSet) {
        withAnimation(.easeInOut(duration: 0.3)) {
            for index in offsets {
                let item = filteredItems[index]
                viewModel.deleteItem(item)
            }
        }
    }

    private var filteredItems: [InventoryItem] {
        let items = viewModel.items
        if searchText.isEmpty && filterLocation == nil {
            return items
        }
        let filtered = items.filter { item in
            let matchesSearch = searchText.isEmpty ||
                item.displayName.localizedCaseInsensitiveContains(searchText) ||
                item.brand?.localizedCaseInsensitiveContains(searchText) == true ||
                item.category?.localizedCaseInsensitiveContains(searchText) == true ||
                item.barcode?.localizedCaseInsensitiveContains(searchText) == true
            let matchesLocation = filterLocation == nil || item.storageLocation == filterLocation
            return matchesSearch && matchesLocation
        }
        return filtered
    }

    private var emptyStateView: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "cart")
                .font(.system(size: 60))
                .foregroundColor(AppColor.secondaryLabel)

            Text("Dolabınız boş")
                .font(AppFont.title2)
                .fontWeight(.bold)
                .foregroundColor(AppColor.label)

            Text("Ürün eklemek için + butonunu kullanın")
                .font(AppFont.body)
                .foregroundColor(AppColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppSpacing.xxLarge)
    }
}

struct InventoryItemRow: View {
    let item: InventoryItem

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.medium) {
            // Leading icon based on category
            CategoryIcon(category: item.category)
                .frame(width: 40, height: 40)
                .background(AppColor.secondaryBackground)
                .cornerRadius(AppRadius.small)

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(item.displayName)
                    .font(AppFont.headline)
                    .foregroundColor(AppColor.label)
                    .lineLimit(1)

                if let brand = item.brand {
                    Text(brand)
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)
                }

                HStack(spacing: AppSpacing.xSmall) {
                    if let category = item.category {
                        Text(category.capitalized)
                            .font(AppFont.caption2)
                            .padding(.horizontal, AppSpacing.xSmall)
                            .padding(.vertical, AppSpacing.xxxSmall)
                            .background(getCategoryColor(category))
                            .cornerRadius(AppRadius.xxxSmall)
                    }

                    Spacer()

                    // Quantity and unit
                    HStack(spacing: 2) {
                        Text("\(Int(item.quantity ?? 0))")
                            .font(AppFont.body)
                            .fontWeight(.medium)
                        Text(item.unit ?? "")
                            .font(AppFont.caption1)
                            .foregroundColor(AppColor.secondaryLabel)
                    }
                }

                // Storage location indicator
                if let location = item.storageLocation {
                    HStack(spacing: AppSpacing.xxxSmall) {
                        Image(systemName: "shippingbox")
                            .font(.caption)
                        Text(location.rawValue.capitalized)
                            .font(AppFont.caption2)
                            .foregroundColor(AppColor.secondaryLabel)
                    }
                }
            }

            Spacer()

            // Chevron indicator
            Image(systemName: "chevron.right")
                .font(AppFont.body)
                .foregroundColor(AppColor.tertiaryLabel)
        }
        .padding()
        .background(AppColor.background)
        .cornerRadius(AppRadius.medium)
        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
    }

    private func getCategoryColor(_ category: String?) -> Color {
        guard let category = category else { return AppColor.secondaryBackground.opacity(0.5) }

        switch category.lowercased() {
        case "meyve", "fruit":
            return AppColor.tertiary.opacity(0.2)
        case "sebze", "vegetable":
            return AppColor.secondary.opacity(0.2)
        case "süt", "dairy":
            return AppColor.primary.opacity(0.2)
        case "et", "meat":
            return AppColor.quaternary.opacity(0.2)
        case " Tahil", "grain":
            return AppColor.tertiary.opacity(0.3)
        default:
            return AppColor.secondaryBackground.opacity(0.5)
        }
    }
}

// Category icon helper
struct CategoryIcon: View {
    let category: String?

    var body: some View {
        Group {
            switch category?.lowercased() {
            case "meyve", "fruit":
                Image(systemName: "applelogo")
            case "sebze", "vegetable":
                Image(systemName: "leaf")
            case "süt", "dairy":
                Image(systemName: "drop.fill")
            case "et", "meat":
                Image(systemName: "leaf.arrow.circlepath")
            case " Tahil", "grain":
                Image(systemName: "chevron.left.forwardslash.chevron.right")
            case "ıçecek", "beverage":
                Image(systemName: "cup.and.saucer")
            case "atıştırmalık", "snack":
                Image(systemName: "takeoutbag.and.cup.and.straw")
            case "tahıl", "cereal":
                Image(systemName: "hare")
            default:
                Image(systemName: "cart")
            }
        }
        .font(.system(size: 20))
        .foregroundColor(.primary)
    }
}

// Detail view for an inventory item (optional, for future use)
struct InventoryItemDetailView: View {
    let item: InventoryItem

    var body: some View {
        Form {
            Section(header: Text("Ürün Bilgisi")
                .font(AppFont.headline)
                .foregroundColor(AppColor.label)) {
                LabeledContent("Ad", value: item.displayName)
                LabeledContent("Marka", value: item.brand ?? "Yok")

                if let quantity = item.quantity, let unit = item.unit {
                    LabeledContent("Miktar", value: "\(quantity, specifier: \"%.0f\") \(unit)")
                } else {
                    LabeledContent("Miktar", value: "Belirtilmemiş")
                }

                LabeledContent("Kategori", value: item.category?.capitalized ?? "Yok")
                LabeledContent("Kaynak", value: item.source.rawValue)
                LabeledContent("Sahip Tipi", value: item.ownerType.rawValue)
                LabeledContent("Oluşturan", value: item.createdBy)

                if let barcode = item.barcode {
                    LabeledContent("Barkod", value: barcode)
                }

                if let location = item.storageLocation {
                    LabeledContent("Depolama Yeri", value: location.rawValue.capitalized)
                }

                if let score = item.nutritionalScore {
                    LabeledContent("Besin Skoru", value: "\(score)")
                }

                LabeledContent("Oluşturma Tarihi", value: item.createdAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Güncelleme Tarihi", value: item.updatedAt.formatted(date: .abbreviated, time: .shortened))
            }
        }
        .navigationTitle(item.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(AppColor.background)
    }
}