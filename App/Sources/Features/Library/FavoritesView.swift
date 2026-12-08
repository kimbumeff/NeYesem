import NeYesemCore
import SwiftUI

/// The recipe library: favorites, collections and the user's own recipes.
/// Pushed inside an existing `NavigationStack`; recipe tiles push `RecipeDetailView`.
struct FavoritesView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case favorites, collections, custom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .favorites: return String(localized: "Favoriler")
            case .collections: return String(localized: "Koleksiyonlar")
            case .custom: return String(localized: "Tariflerim")
            }
        }
    }

    @Environment(RecipeLibrary.self) private var library
    @State private var tab: Tab = .favorites
    @State private var isCreatingCollection = false
    @State private var renaming: RecipeCollection?
    @State private var pendingDeletion: RecipeCollection?
    @State private var isCreatingRecipe = false
    @State private var editingRecipe: Recipe?
    @State private var pendingRecipeDeletion: Recipe?

    init() {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s4) {
                Picker("Bölüm", selection: $tab) {
                    ForEach(Tab.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("library_tabs")

                switch tab {
                case .favorites: favoritesContent
                case .collections: collectionsContent
                case .custom: customContent
                }
            }
            .screenMargin()
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s8)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Tarif Defterim")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .motion(.appear, value: tab)
        .sheet(isPresented: $isCreatingCollection) {
            CollectionEditorSheet(title: String(localized: "Yeni koleksiyon"), initialName: "", initialEmoji: RecipeCollection.defaultEmoji) { name, emoji in
                _ = library.createCollection(name: name, emoji: emoji)
            }
        }
        .sheet(item: $renaming) { collection in
            CollectionEditorSheet(
                title: String(localized: "Koleksiyonu düzenle"),
                initialName: collection.name,
                initialEmoji: collection.emoji,
                excludedID: collection.id
            ) { name, emoji in
                library.renameCollection(collection, to: name, emoji: emoji)
            }
        }
        .sheet(isPresented: $isCreatingRecipe) {
            CustomRecipeEditor(recipe: nil)
        }
        .sheet(item: $editingRecipe) { recipe in
            CustomRecipeEditor(recipe: recipe)
        }
        .confirmationDialog(
            "Tarif silinsin mi?",
            isPresented: Binding(get: { pendingRecipeDeletion != nil }, set: { if !$0 { pendingRecipeDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingRecipeDeletion
        ) { recipe in
            Button("\(recipe.title) tarifini sil", role: .destructive) {
                library.deleteCustomRecipe(recipe)
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Tarif, notun ve fotoğrafı kalıcı olarak silinir.")
        }
        .confirmationDialog(
            "Koleksiyon silinsin mi?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { collection in
            Button("\(collection.name) koleksiyonunu sil", role: .destructive) {
                library.deleteCollection(collection)
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("İçindeki tarifler silinmez, yalnızca bu liste kaldırılır.")
        }
        .alert(
            "Bir sorun oluştu",
            isPresented: Binding(get: { library.userMessage != nil }, set: { if !$0 { library.userMessage = nil } }),
            actions: { Button("Tamam", role: .cancel) {} },
            message: { Text(library.userMessage ?? "") }
        )
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    isCreatingCollection = true
                } label: {
                    Label("Yeni koleksiyon", systemImage: "folder.badge.plus")
                }
                Button {
                    isCreatingRecipe = true
                } label: {
                    Label("Yeni tarif yaz", systemImage: "square.and.pencil")
                }
            } label: {
                Image(systemName: "plus")
                    .foregroundStyle(Color.ink)
                    .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
            }
            .accessibilityLabel("Ekle")
            .accessibilityIdentifier("library_add")
        }
    }

    // MARK: Favorites

    @ViewBuilder
    private var favoritesContent: some View {
        let favorites = library.favoriteRecipes
        if favorites.isEmpty {
            RecipeEmptyBlock(
                title: String(localized: "Henüz favorin yok"),
                message: String(localized: "Beğendiğin bir tarifte kalbe dokun, burada seni beklesin.")
            )
        } else {
            LibraryRecipeGrid(recipes: favorites) { recipe in
                Button(role: .destructive) {
                    library.toggleFavorite(recipe)
                } label: {
                    Label("Favorilerden çıkar", systemImage: "heart.slash")
                }
            }
        }
    }

    // MARK: Collections

    private var collectionsContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink {
                FavoriteCollectionDetailView()
            } label: {
                CollectionRow(
                    emoji: "",
                    name: RecipeLibrarySnapshot.favoritesName.localizedKey,
                    count: library.favoriteIDs.count,
                    previews: Array(library.favoriteRecipes.prefix(3))
                )
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityIdentifier("collection_favorites")
            Rule(.hair)

            ForEach(Array(library.collections.enumerated()), id: \.element.id) { index, collection in
                NavigationLink {
                    CollectionDetailView(collectionID: collection.id)
                } label: {
                    CollectionRow(
                        emoji: collection.emoji,
                        name: collection.name,
                        count: library.recipes(in: collection).count,
                        previews: Array(library.recipes(in: collection).prefix(3))
                    )
                }
                .buttonStyle(PressableRowStyle())
                .contextMenu {
                    Button {
                        renaming = collection
                    } label: {
                        Label("Yeniden adlandır", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        pendingDeletion = collection
                    } label: {
                        Label("Sil", systemImage: "trash")
                    }
                }
                Rule(.hair)
            }

            if library.collections.isEmpty {
                RecipeEmptyBlock(
                    title: String(localized: "Kendi listelerini oluştur"),
                    message: String(localized: "\"Hafta içi akşam\", \"Misafir sofrası\" gibi koleksiyonlarla tariflerini düzenle."),
                    primary: RecipeEmptyBlock.Action(title: String(localized: "Koleksiyon oluştur")) { isCreatingCollection = true }
                )
            }
        }
    }

    // MARK: Custom recipes

    @ViewBuilder
    private var customContent: some View {
        let recipes = library.customRecipes
        if recipes.isEmpty {
            RecipeEmptyBlock(
                title: String(localized: "Kendi tarifini yaz"),
                message: String(localized: "Annenden kalan tarifler, kendi buluşların… Hepsi burada, dolabınla eşleşsin."),
                primary: RecipeEmptyBlock.Action(title: String(localized: "Yeni tarif yaz"), identifier: "custom_recipe_new") { isCreatingRecipe = true }
            )
        } else {
            Button {
                isCreatingRecipe = true
            } label: {
                Label("Yeni tarif yaz", systemImage: "square.and.pencil")
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("custom_recipe_new")

            LibraryRecipeGrid(recipes: Array(recipes.reversed())) { recipe in
                Button {
                    editingRecipe = recipe
                } label: {
                    Label("Düzenle", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    pendingRecipeDeletion = recipe
                } label: {
                    Label("Tarifi sil", systemImage: "trash")
                }
            }
        }
    }
}

// MARK: - Shared pieces

/// Ruled list of library rows; each row pushes the recipe detail. (Kept the v1 "grid" name: the
/// library shows the same row pattern as the recipe browser now, no tiles.)
struct LibraryRecipeGrid<MenuItems: View>: View {
    let recipes: [Recipe]
    @ViewBuilder let menuItems: (Recipe) -> MenuItems

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(recipes) { recipe in
                NavigationLink {
                    RecipeDetailView(recipe: recipe)
                } label: {
                    LibraryRecipeTile(recipe: recipe)
                }
                .buttonStyle(PressableRowStyle())
                .contextMenu { menuItems(recipe) }
                Rule(.hair)
            }
        }
    }
}

/// Collection entry: name, count, up to three overlapping plates, chevron. Hairline rows, no card.
/// `emoji` is the user's choice, kept in the data and the collection menu; rows stay emoji-free.
private struct CollectionRow: View {
    let emoji: String
    let name: String
    let count: Int
    let previews: [Recipe]

    var body: some View {
        HStack(spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(verbatim: name)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                Text(count == 0 ? "Boş" : "\(count) tarif")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
            Spacer(minLength: Space.s2)
            HStack(spacing: -Space.s3) {
                ForEach(previews) { recipe in
                    PlateImage(recipe: recipe, size: .xs)
                }
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(count) tarif")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Collection screens

/// The implicit "Favoriler" collection.
private struct FavoriteCollectionDetailView: View {
    @Environment(RecipeLibrary.self) private var library

    var body: some View {
        let favorites = library.favoriteRecipes
        ScrollView {
            Group {
                if favorites.isEmpty {
                    RecipeEmptyBlock(
                        title: String(localized: "Henüz favorin yok"),
                        message: String(localized: "Beğendiğin bir tarifte kalbe dokun, burada seni beklesin.")
                    )
                } else {
                    LibraryRecipeGrid(recipes: favorites) { recipe in
                        Button(role: .destructive) {
                            library.toggleFavorite(recipe)
                        } label: {
                            Label("Favorilerden çıkar", systemImage: "heart.slash")
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(RecipeLibrarySnapshot.favoritesName.localizedKey)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One user collection: its recipes, plus rename and delete.
private struct CollectionDetailView: View {
    @Environment(RecipeLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    let collectionID: UUID
    @State private var isRenaming = false
    @State private var isConfirmingDeletion = false

    var body: some View {
        if let collection = library.collection(id: collectionID) {
            content(collection)
        } else {
            ScrollView {
                RecipeEmptyBlock(
                    title: String(localized: "Koleksiyon bulunamadı"),
                    message: String(localized: "Bu koleksiyon silinmiş olabilir.")
                )
                .screenMargin()
            }
            .paperBackground()
        }
    }

    private func content(_ collection: RecipeCollection) -> some View {
        let recipes = library.recipes(in: collection)
        return ScrollView {
            Group {
                if recipes.isEmpty {
                    RecipeEmptyBlock(
                        title: String(localized: "Bu koleksiyon boş"),
                        message: String(localized: "Bir tarifi açıp üst menüden \"Koleksiyona ekle\"yi seç.")
                    )
                } else {
                    LibraryRecipeGrid(recipes: recipes) { recipe in
                        Button(role: .destructive) {
                            library.remove(recipe, from: collection)
                        } label: {
                            Label("Koleksiyondan çıkar", systemImage: "minus.circle")
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle(collection.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        isRenaming = true
                    } label: {
                        Label("Yeniden adlandır", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        isConfirmingDeletion = true
                    } label: {
                        Label("Koleksiyonu sil", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.ink)
                        .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
                }
                .accessibilityLabel("Koleksiyon seçenekleri")
            }
        }
        .sheet(isPresented: $isRenaming) {
            CollectionEditorSheet(
                title: String(localized: "Koleksiyonu düzenle"),
                initialName: collection.name,
                initialEmoji: collection.emoji,
                excludedID: collection.id
            ) { name, emoji in
                library.renameCollection(collection, to: name, emoji: emoji)
            }
        }
        .confirmationDialog("Koleksiyon silinsin mi?", isPresented: $isConfirmingDeletion, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                library.deleteCollection(collection)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("İçindeki tarifler silinmez, yalnızca bu liste kaldırılır.")
        }
    }
}
