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
                library.toggleFavorite(recipe)
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(IconButtonStyle())
            .sensoryFeedback(.selection, trigger: isFavorite)
            .accessibilityLabel(isFavorite ? "Favorilerden çıkar" : "Favorilere ekle")
            .accessibilityIdentifier("favorite_toggle")

            Menu {
                collectionMenuContent
            } label: {
                Image(systemName: "text.badge.plus")
                    .foregroundStyle(Color.ink)
                    .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
            }
            .accessibilityLabel("Koleksiyona ekle")
            .accessibilityIdentifier("add_to_collection")
        }
        .sheet(isPresented: $isCreatingCollection) {
            CollectionEditorSheet(title: String(appLocalized: "Yeni koleksiyon"), initialName: "", initialEmoji: RecipeCollection.defaultEmoji) { name, emoji in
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
                checkLabel(RecipeLibrarySnapshot.favoritesName.localizedKey, emoji: "", isOn: library.isFavorite(recipe))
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
        let title: String = emoji.isEmpty ? name : "\(emoji) \(name)"
        if isOn {
            Label(title, systemImage: "checkmark")
        } else {
            Text(verbatim: title)
        }
    }
}

// MARK: - Notes

/// "Notlarım" (recipe-detail.md ⑫): kicker header with a cobalt "Düzenle"/"Not ekle", the note in
/// New York italic, the rating and the date. No card.
struct RecipeNoteSection: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    @State private var isEditing = false

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    var body: some View {
        let note = library.note(for: recipe)
        VStack(alignment: .leading, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s2) {
                Rule(.section)
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Kicker(String(appLocalized: "Notlarım"))
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Space.s2)
                    Button(note == nil ? "Not ekle" : "Düzenle") {
                        isEditing = true
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("recipe_note_edit")
                }
            }
            if let note {
                if !note.text.isEmpty {
                    Text(note.text)
                        .typeStyle(.reading)
                        .italic()
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recipe_note_text")
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    if let rating = note.rating {
                        StarRatingView(rating: rating)
                    }
                    Text("Son güncelleme: \(note.updatedAt.formatted(date: .abbreviated, time: .omitted))")
                        .typeStyle(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            } else {
                Text("Kendine küçük notlar bırak: tuzu azalt, fırını biraz daha uzun tut… Puanını da ekleyebilirsin.")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $isEditing) {
            RecipeNoteEditorSheet(recipe: recipe, note: note) { text, rating in
                library.setNote(text, rating: rating, for: recipe)
            }
        }
    }
}

/// Read-only row of five stars in `ink` (system symbols, not numerals).
struct StarRatingView: View {
    let rating: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: Space.s1 / 2) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= rating ? "star.fill" : "star")
                    .font(.system(size: size, weight: .regular))
                    .foregroundStyle(index <= rating ? Color.ink : Color.ruleStrong)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puanın: 5 üzerinden \(rating)")
    }
}

/// Tappable stars; tapping the current rating clears it.
private struct StarRatingPicker: View {
    @Binding var rating: Int?
    @ScaledMetric(relativeTo: .title2) private var starSize: CGFloat = 26

    init(rating: Binding<Int?>) {
        _rating = rating
    }

    var body: some View {
        HStack(spacing: Space.s2) {
            ForEach(1...5, id: \.self) { index in
                let isOn = index <= (rating ?? 0)
                Button {
                    rating = rating == index ? nil : index
                } label: {
                    Image(systemName: isOn ? "star.fill" : "star")
                        .font(.system(size: starSize, weight: .regular))
                        .foregroundStyle(isOn ? Color.ink : Color.ruleStrong)
                        .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableRowStyle())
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
            .navigationTitle(recipe.displayTitle)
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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Space.s2), count: 8)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Space.s3) {
                        Text(emoji)
                            .font(.system(size: 30))
                            .frame(width: 48, height: 48)
                            .overlay(Circle().strokeBorder(Color.ruleStrong, lineWidth: 1))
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
                            .foregroundStyle(Color.accent)
                    }
                }
                Section("Simge") {
                    LazyVGrid(columns: columns, spacing: Space.s2) {
                        ForEach(Self.emojiChoices, id: \.self) { choice in
                            Button {
                                emoji = choice
                            } label: {
                                Text(choice)
                                    .font(.system(size: 24))
                                    .frame(width: 38, height: 38)
                                    .overlay(Circle().strokeBorder(choice == emoji ? Color.cobalt : Color.clear, lineWidth: Rule.heavyWidth))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(choice == emoji ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, Space.s1)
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

// MARK: - Artwork and rows

/// Recipe image on a plate circle that prefers the user's own photo for custom recipes. Fills the
/// (square) frame it is given. `cornerRadius` / `emojiSize` are v1 parameters, kept for source
/// compatibility and ignored.
struct LibraryRecipeArtwork: View {
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    var cornerRadius: CGFloat = Theme.cornerRadius
    var emojiSize: CGFloat = 64

    var body: some View {
        if let photo = library.photo(for: recipe) {
            RecipePhotoPlate(image: photo, size: .hero)
        } else {
            PlateImage(recipe: recipe, size: .hero)
        }
    }
}

/// Library list row (derived from RecipeRow, SYSTEM.md §5.4): plate (user photo first), title,
/// fact line, rating, favorite mark, and the pantry match on the trailing edge. No card.
struct LibraryRecipeTile: View {
    @Environment(RecipeLibrary.self) private var library
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            RuledRecipeRow(match: store.match(for: recipe), photo: library.photo(for: recipe))
            if hasExtras {
                HStack(spacing: Space.s3) {
                    if let rating = library.note(for: recipe)?.rating {
                        StarRatingView(rating: rating, size: 11)
                    }
                    if library.isFavorite(recipe) {
                        Image(systemName: "heart.fill")
                            .imageScale(.small)
                            .foregroundStyle(Color.ink)
                            .accessibilityLabel(Text("Favoriler"))
                    }
                }
                .padding(.bottom, Space.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var hasExtras: Bool {
        library.note(for: recipe)?.rating != nil || library.isFavorite(recipe)
    }
}
