import NeYesemCore
import SwiftUI

/// "Hızlı ekle": tap illustrated products to add a portion each, fine-tune with − / +, then put
/// everything in the pantry with one button. Units are picked per product (`DefaultPortions`).
/// `header` sits above the search field (the add sheet puts its other add options there).
/// The basket is owned by the caller so the add sheet can guard it when another path finishes.
struct QuickAddView<Header: View>: View {
    @Environment(KitchenStore.self) private var store
    let onFinish: () -> Void
    let header: Header

    @Binding private var cart: QuickAddCart
    @State private var shelf: QuickAddShelf = .produce
    @State private var showsPickedOnly = false
    @State private var query = ""
    @State private var confirmingClose = false
    @State private var plusTick = 0
    @State private var minusTick = 0
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    init(cart: Binding<QuickAddCart>, onFinish: @escaping () -> Void, @ViewBuilder header: () -> Header) {
        self._cart = cart
        self.onFinish = onFinish
        self.header = header()
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Searching looks through every shelf; otherwise the chosen shelf (or what's picked).
    private var visibleProducts: [QuickProduct] {
        if !trimmedQuery.isEmpty {
            let found = QuickAddCatalog.allProducts.filter { TextSearch.matches($0.name, query: trimmedQuery) }
            let foundIds = Set(found.map(\.id))
            let picked = cart.selections.map(\.product).filter {
                TextSearch.matches($0.name, query: trimmedQuery) && !foundIds.contains($0.id)
            }
            // Not in the catalog: offer the typed name itself as a tile.
            let custom = QuickProduct(name: TextNormalizer.normalize(trimmedQuery), category: CategoryGuesser.guess(trimmedQuery))
            let shownIds = foundIds.union(picked.map(\.id))
            let isKnown = found.contains { TextSearch.fold($0.name) == TextSearch.fold(trimmedQuery) }
            let includesCustom = !isKnown && !shownIds.contains(custom.id)
            return found + picked + (includesCustom ? [custom] : [])
        }
        if showsPickedOnly, !cart.isEmpty {
            return cart.selections.map(\.product)
        }
        return QuickAddCatalog.products(on: shelf)
    }

    /// Units already used in the pantry, so a restock adds in the same unit and merges.
    private var pantryUnits: [String: MeasureUnit] {
        let pairs = store.inventory.compactMap { item -> (String, MeasureUnit)? in
            guard item.quantity != nil, let unit = item.unit else { return nil }
            return (item.normalizedName, unit)
        }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s4) {
                header
                SectionHeader(String(appLocalized: "Hızlı ekle"))
                    .padding(.top, Space.s2)
                searchField
                if trimmedQuery.isEmpty {
                    shelfWords
                }
                grid
            }
            .screenMargin()
            .padding(.bottom, Space.s5)
        }
        .scrollDismissesKeyboard(.immediately)
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { commitBar.readableContentWidth() }
        .navigationTitle("Dolaba ekle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Kapat", action: close)
            }
        }
        .interactiveDismissDisabled(!cart.isEmpty)
        .confirmationDialog("Seçtiklerin henüz dolabında değil", isPresented: $confirmingClose, titleVisibility: .visible) {
            Button("\(cart.count) ürünü ekle ve kapat", action: commit)
            Button("Eklemeden kapat", role: .destructive, action: onFinish)
            Button("Vazgeç", role: .cancel) {}
        }
        .sensoryFeedback(.selection, trigger: plusTick)
        .sensoryFeedback(.selection, trigger: minusTick)
        .onChange(of: cart.isEmpty) { _, isEmpty in
            if isEmpty { showsPickedOnly = false }
        }
    }

    // MARK: Pieces

    private var searchField: some View {
        HStack(spacing: Space.s2) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            TextField("Ürün ara: peynir, kıyma, roka…", text: $query)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .focused($searchFocused)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("quick_search")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.inkSoft)
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .shelfFieldSurface()
    }

    /// WordFilterRow: shelf names as words; the selected one is `ink` with a 2pt underline.
    private var shelfWords: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s5) {
                ForEach(QuickAddShelf.allCases) { item in
                    shelfWord(item.title, isSelected: !showsPickedOnly && shelf == item, id: "quick_filter_\(item.rawValue)") {
                        shelf = item
                        showsPickedOnly = false
                    }
                }
                if !cart.isEmpty {
                    shelfWord(String(appLocalized: "Seçtiklerin (\(cart.count))"), isSelected: showsPickedOnly, id: "quick_filter_picked") {
                        showsPickedOnly = true
                    }
                    .transition(.opacity)
                }
            }
        }
        .motion(.state, value: cart.isEmpty)
        .accessibilityLabel("Filtre")
        .accessibilityElement(children: .contain)
    }

    private func shelfWord(_ title: String, isSelected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) { action() }
        } label: {
            Text(title)
                .typeStyle(.button)
                .foregroundStyle(isSelected ? Color.ink : Color.inkSoft)
                .padding(.vertical, Space.s2)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isSelected ? Color.ink : Color.clear)
                        .frame(height: Rule.heavyWidth)
                }
                .frame(minHeight: Theme.minHit)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    /// The one legitimate grid in the app: 3 columns on iPhone, 2 at accessibility sizes, 5 on iPad.
    private var gridColumns: [GridItem] {
        let count: Int
        if dynamicTypeSize.isAccessibilitySize {
            count = 2
        } else if horizontalSizeClass == .regular {
            count = 5
        } else {
            count = 3
        }
        return Array(repeating: GridItem(.flexible(), spacing: Space.s3, alignment: .top), count: count)
    }

    private var grid: some View {
        let units = pantryUnits
        let products = visibleProducts
        return LazyVGrid(columns: gridColumns, alignment: .leading, spacing: Space.s5) {
            ForEach(products) { product in
                QuickAddTile(
                    product: product,
                    selection: cart.selection(for: product),
                    portion: portion(for: product, pantryUnits: units),
                    onPlus: { plus(product, units: units) },
                    onMinus: { minus(product) }
                )
            }
        }
        .padding(.top, Space.s2)
    }

    /// Bottom action bar: one-line selection summary + the screen's single coral button.
    private var commitBar: some View {
        VStack(spacing: Space.s2) {
            if !cart.isEmpty {
                Text(cart.summary)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            Button(action: commit) {
                Text(cart.isEmpty ? "Eklemek için ürünlere dokun" : "\(cart.count) ürünü dolabıma ekle")
                    .countTransition(value: cart.count)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(cart.isEmpty)
            .accessibilityIdentifier("quick_commit")
        }
        .padding(.horizontal, Theme.screenMargin)
        .padding(.vertical, Space.s4)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                Rule(.hair)
                Color.paper
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .motion(.state, value: cart.isEmpty)
    }

    // MARK: Actions

    private func portion(for product: QuickProduct, pantryUnits: [String: MeasureUnit]) -> DefaultPortion {
        if let picked = cart.selection(for: product) { return picked.portion }
        let existingUnit = pantryUnits[TextNormalizer.normalizeIngredient(product.name)]
        return DefaultPortions.step(for: product.name, category: product.category, unit: existingUnit)
    }

    private func plus(_ product: QuickProduct, units: [String: MeasureUnit]) {
        let step = self.portion(for: product, pantryUnits: units)
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            cart = cart.adding(product, portion: step)
        }
        plusTick += 1
    }

    private func minus(_ product: QuickProduct) {
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            cart = cart.removing(product)
        }
        minusTick += 1
    }

    private func commit() {
        guard !cart.isEmpty else { return }
        store.addInventoryBatch(cart.additions)
        cart = QuickAddCart()
        onFinish()
    }

    private func close() {
        if cart.isEmpty {
            onFinish()
        } else {
            confirmingClose = true
        }
    }
}

/// QuickAddTile: a cut-out ingredient plate, the name and "+1 adet". Tapping the plate adds a
/// portion; once picked, an olive ring and check badge mark the plate and an inline `[ − 2 adet + ]`
/// replaces the hint (selection reads without colour).
struct QuickAddTile: View {
    let product: QuickProduct
    let selection: QuickSelection?
    let portion: DefaultPortion
    let onPlus: () -> Void
    let onMinus: () -> Void

    private var isPicked: Bool { selection != nil }

    /// Visible width of the tile's − / + glyph areas; the hit area is widened to 44pt.
    private static let stepGlyphWidth: CGFloat = 32
    private static let pickedRingWidth: CGFloat = 3
    private static let badge: CGFloat = 22

    var body: some View {
        VStack(spacing: Space.s2) {
            Button(action: onPlus) {
                VStack(spacing: Space.s2) {
                    PlateImage(ingredient: product.name, size: .m)
                        .padding(Space.s1)
                        .overlay {
                            Circle()
                                .strokeBorder(isPicked ? Color.olive : Color.clear, lineWidth: Self.pickedRingWidth)
                        }
                        .overlay(alignment: .topTrailing) {
                            if isPicked {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.raised)
                                    .frame(width: Self.badge, height: Self.badge)
                                    .background(Circle().fill(Color.olive))
                                    .transition(.scale.combined(with: .opacity))
                                    .accessibilityHidden(true)
                            }
                        }
                    Text(IngredientNames.displayStored(product.displayName))
                        .typeStyle(isPicked ? .rowTitle : .callout)
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .top)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableRowStyle())
            .accessibilityLabel(IngredientNames.displayStored(product.displayName))
            .accessibilityValue(selection?.amountText ?? String(appLocalized: "Eklenmedi"))
            .accessibilityHint("Dokununca \(portion.localizedStepText) ekler")
            .accessibilityIdentifier("quick_\(product.slug)")

            stepper
                .frame(minHeight: Theme.minHit)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var stepper: some View {
        if let selection {
            HStack(spacing: 0) {
                stepButton("minus", label: String(appLocalized: "\(IngredientNames.displayStored(product.displayName)) azalt"), id: "quick_minus_\(product.slug)", action: onMinus)
                Text(selection.amountText)
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .countTransition(value: selection.amountText)
                    .accessibilityHidden(true)
                stepButton("plus", label: String(appLocalized: "\(IngredientNames.displayStored(product.displayName)) artır"), id: "quick_plus_\(product.slug)", action: onPlus)
            }
            .frame(height: Theme.minHit)
            .background(Capsule().fill(Color.raised))
            .overlay(Capsule().strokeBorder(Color.rule, lineWidth: 1))
            .transition(.opacity)
        } else {
            Text("+ \(portion.localizedStepText)")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    private func stepButton(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .fontWeight(.medium)
                .foregroundStyle(Color.ink)
                .frame(width: Self.stepGlyphWidth, height: Theme.minHit)
                .contentShape(Rectangle())
                .expandedHitArea((Theme.minHit - Self.stepGlyphWidth) / 2, edges: .horizontal)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
