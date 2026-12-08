import NeYesemCore
import SwiftUI

// MARK: - Toolbar: favorite + collections

/// Heart toggle and "Koleksiyona ekle" menu for a recipe screen's toolbar.
/// A plain `HStack` of buttons, so it can sit inside a `ToolbarItem` / `ToolbarItemGroup`.
struct RecipeLibraryToolbarItems: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    @State private var isCreatingCollection = false

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    var body: some View {
        let isFavorite = library.isFavorite(recipe)
        HStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    library.toggleFavorite(recipe)
                }
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .foregroundStyle(isFavorite ? Color.tomato : Color.ink)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: isFavorite)
                    .frame(width: 44, height: 44)
            }
            .sensoryFeedback(.impact(flexibility: .soft), trigger: isFavorite)
            .accessibilityLabel(isFavorite ? "Favorilerden çıkar" : "Favorilere ekle")
            .accessibilityIdentifier("favorite_toggle")

            Menu {
                collectionMenuContent
            } label: {
                Image(systemName: "text.badge.plus")
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Koleksiyona ekle")
            .accessibilityIdentifier("add_to_collection")
        }
        .sheet(isPresented: $isCreatingCollection) {
            CollectionEditorSheet(title: String(localized: "Yeni koleksiyon"), initialName: "", initialEmoji: RecipeCollection.defaultEmoji) { name, emoji in
                _ = library.createCollection(name: name, emoji: emoji, adding: recipe)
            }
        }
    }

    @ViewBuilder
    private var collectionMenuContent: some View {
        Section("Koleksiyona ekle") {
            Button {
                library.toggleFavorite(recipe)
            } label: {
                checkLabel(RecipeLibrarySnapshot.favoritesName.localizedKey, emoji: "❤️", isOn: library.isFavorite(recipe))
            }
            ForEach(library.collections) { collection in
                Button {
                    library.toggle(recipe, in: collection)
                } label: {
                    checkLabel(collection.name, emoji: collection.emoji, isOn: collection.contains(recipe.id))
                }
            }
        }
        Button {
            isCreatingCollection = true
        } label: {
            Label("Yeni koleksiyon…", systemImage: "plus")
        }
    }

    @ViewBuilder
    private func checkLabel(_ name: String, emoji: String, isOn: Bool) -> some View {
        if isOn {
            Label("\(emoji) \(name)", systemImage: "checkmark")
        } else {
            Text("\(emoji) \(name)")
        }
    }
}

// MARK: - Notes card

/// "Notlarım" card: the user's private note and star rating, with an edit sheet.
struct RecipeNoteSection: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    @State private var isEditing = false

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    var body: some View {
        let note = library.note(for: recipe)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeading(title: String(localized: "Notlarım"), symbol: "note.text", tint: .plum)
                Button(note == nil ? "Not ekle" : "Düzenle") {
                    isEditing = true
                }
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.tomato)
                .accessibilityIdentifier("recipe_note_edit")
            }
            if let note {
                if let rating = note.rating {
                    StarRatingView(rating: rating)
                }
                if !note.text.isEmpty {
                    Text(note.text)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recipe_note_text")
                }
                Text("Son güncelleme: \(note.updatedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
            } else {
                Text("Kendine küçük notlar bırak: tuzu azalt, fırını biraz daha uzun tut… Puanını da ekleyebilirsin.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .sheet(isPresented: $isEditing) {
            RecipeNoteEditorSheet(recipe: recipe, note: note) { text, rating in
                library.setNote(text, rating: rating, for: recipe)
            }
        }
    }
}

/// Read-only row of five stars.
struct StarRatingView: View {
    let rating: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= rating ? "star.fill" : "star")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(index <= rating ? Color.saffron : Color.inkSoft.opacity(0.4))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puanın: 5 üzerinden \(rating)")
    }
}

/// Tappable stars; tapping the current rating clears it.
private struct StarRatingPicker: View {
    @Binding var rating: Int?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...5, id: \.self) { index in
                let isOn = index <= (rating ?? 0)
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                        rating = rating == index ? nil : index
                    }
                } label: {
                    Image(systemName: isOn ? "star.fill" : "star")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(isOn ? Color.saffron : Color.inkSoft.opacity(0.45))
                        .symbolEffect(.bounce, value: isOn)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(index) yıldız")
                .accessibilityAddTraits(rating == index ? .isSelected : [])
                .accessibilityIdentifier("recipe_note_star_\(index)")
            }
        }
        .sensoryFeedback(.selection, trigger: rating)
    }
}

private struct RecipeNoteEditorSheet: View {
    let recipe: Recipe
    let onSave: (String, Int?) -> Void
    @State private var text: String
    @State private var rating: Int?
    @Environment(\.dismiss) private var dismiss

    init(recipe: Recipe, note: RecipeNote?, onSave: @escaping (String, Int?) -> Void) {
        self.recipe = recipe
        self.onSave = onSave
        _text = State(initialValue: note?.text ?? "")
        _rating = State(initialValue: note?.rating)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Puanın") {
                    StarRatingPicker(rating: $rating)
                        .frame(maxWidth: .infinity)
                }
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 180)
                        .scrollContentBackground(.hidden)
                        .accessibilityLabel("Not")
                        .accessibilityIdentifier("recipe_note_editor")
                } header: {
                    Text("Notun")
                } footer: {
                    Text("Notların yalnızca bu cihazda saklanır.")
                }
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        onSave(text, rating)
                        dismiss()
                    }
                    .accessibilityIdentifier("recipe_note_save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Collection editor

/// Name + emoji form used to create or rename a collection.
struct CollectionEditorSheet: View {
    static let emojiChoices = ["📒", "❤️", "⭐️", "🍲", "🥗", "🍰", "🍝", "🥘", "🍳", "🎉", "🌙", "⏱️", "🌿", "🔥", "🧺", "👶"]

    let title: String
    let excludedID: UUID?
    let onSave: (String, String) -> Void
    @Environment(RecipeLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var emoji: String
    @FocusState private var isNameFocused: Bool

    init(
        title: String,
        initialName: String,
        initialEmoji: String,
        excludedID: UUID? = nil,
        onSave: @escaping (String, String) -> Void
    ) {
        self.title = title
        self.excludedID = excludedID
        self.onSave = onSave
        _name = State(initialValue: initialName)
        _emoji = State(initialValue: initialEmoji)
    }

    private var cleanedName: String? { RecipeLibrarySnapshot.cleanedCollectionName(name) }
    private var isTaken: Bool {
        guard let cleanedName else { return false }
        return library.isNameTaken(cleanedName, excluding: excludedID)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 8)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(emoji)
                            .font(.system(size: 30))
                            .frame(width: 48, height: 48)
                            .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
                            .accessibilityHidden(true)
                        TextField("Ör. Hafta içi akşam", text: $name)
                            .focused($isNameFocused)
                            .submitLabel(.done)
                            .onSubmit(save)
                            .accessibilityIdentifier("collection_name")
                    }
                } footer: {
                    if isTaken {
                        Text("Bu adda bir koleksiyonun zaten var.")
                            .foregroundStyle(Color.tomato)
                    }
                }
                Section("Simge") {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(Self.emojiChoices, id: \.self) { choice in
                            Button {
                                emoji = choice
                            } label: {
                                Text(choice)
                                    .font(.system(size: 24))
                                    .frame(width: 38, height: 38)
                                    .background(
                                        Circle().fill(choice == emoji ? Color.tomato.opacity(0.16) : Color.clear)
                                    )
                                    .overlay(Circle().strokeBorder(choice == emoji ? Color.tomato : Color.clear, lineWidth: 1.5))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(choice == emoji ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .disabled(cleanedName == nil || isTaken)
                        .accessibilityIdentifier("collection_save")
                }
            }
            .onAppear { isNameFocused = true }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard let cleanedName, !isTaken else { return }
        onSave(cleanedName, emoji)
        dismiss()
    }
}

// MARK: - Artwork and tiles

/// Recipe artwork that prefers the user's own photo for custom recipes.
struct LibraryRecipeArtwork: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    var cornerRadius: CGFloat = Theme.cornerRadius
    var emojiSize: CGFloat = 64

    var body: some View {
        if let photo = library.photo(for: recipe) {
            Color.well
                .overlay {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .accessibilityHidden(true)
        } else {
            RecipeArtwork(recipe: recipe, cornerRadius: cornerRadius, emojiSize: emojiSize)
        }
    }
}

/// Grid tile for the library: artwork with category tag, serif title, time/difficulty pills.
struct LibraryRecipeTile: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LibraryRecipeArtwork(recipe: recipe, cornerRadius: 0, emojiSize: 48)
                .frame(height: 120)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(alignment: .topLeading) {
                    CategoryTag(category: recipe.category)
                        .padding(8)
                }
                .overlay(alignment: .topTrailing) {
                    if library.isFavorite(recipe) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 26, height: 26)
                            .background(Color.tomato, in: Circle())
                            .padding(8)
                    }
                }
            VStack(alignment: .leading, spacing: 8) {
                Text(recipe.title)
                    .font(.system(.subheadline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2, reservesSpace: true)
                RecipePills(recipe: recipe)
                if let rating = library.note(for: recipe)?.rating {
                    StarRatingView(rating: rating, size: 11)
                }
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(Color.rule.opacity(0.7), lineWidth: 0.5)
        )
        .softShadow()
        .accessibilityElement(children: .combine)
    }
}
