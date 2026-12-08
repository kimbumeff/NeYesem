import NeYesemCore
import SwiftUI

/// "Hızlı ekle": tap illustrated products to add a portion each, fine-tune with − / +, then put
/// everything in the pantry with one button. Units are picked per product (`DefaultPortions`).
/// `header` sits above the search field (the add sheet puts its other add options there).
struct QuickAddView<Header: View>: View {
    @Environment(KitchenStore.self) private var store
    let onFinish: () -> Void
    let header: Header

    @State private var cart = QuickAddCart()
    @State private var shelf: QuickAddShelf = .produce
    @State private var showsPickedOnly = false
    @State private var query = ""
    @State private var confirmingClose = false
    @State private var plusTick = 0
    @State private var minusTick = 0
    @FocusState private var searchFocused: Bool

    init(onFinish: @escaping () -> Void, @ViewBuilder header: () -> Header) {
        self.onFinish = onFinish
        self.header = header()
    }

    private static var stepAnimation: Animation { .spring(response: 0.3, dampingFraction: 0.72) }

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
            VStack(alignment: .leading, spacing: 14) {
                header
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hızlı ekle")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Dokun, + / − ile ayarla, hepsini tek seferde ekle.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                }
                .padding(.top, 4)
                searchField
                if trimmedQuery.isEmpty {
                    filterChips
                }
                grid
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.immediately)
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { commitBar.readableContentWidth() }
        .navigationTitle("Dolabına ekle")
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
        .sensoryFeedback(.increase, trigger: plusTick)
        .sensoryFeedback(.decrease, trigger: minusTick)
        .onChange(of: cart.isEmpty) { _, isEmpty in
            if isEmpty { showsPickedOnly = false }
        }
    }

    // MARK: Pieces

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            TextField("Ürün ara: peynir, kıyma, roka…", text: $query)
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
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                        .expandedHitArea(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(minHeight: 44)
        .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(QuickAddShelf.allCases) { item in
                    chip(item.title, isSelected: !showsPickedOnly && shelf == item, id: "quick_filter_\(item.rawValue)") {
                        shelf = item
                        showsPickedOnly = false
                    }
                }
                if !cart.isEmpty {
                    chip(String(localized: "Seçtiklerin (\(cart.count))"), isSelected: showsPickedOnly, id: "quick_filter_picked") {
                        showsPickedOnly = true
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.vertical, 2)
        }
        .animation(Self.stepAnimation, value: cart.isEmpty)
    }

    private func chip(_ title: String, isSelected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color.onTomato : Color.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(isSelected ? Color.tomato : Color.well, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var grid: some View {
        let units = pantryUnits
        let products = visibleProducts
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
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
    }

    private var commitBar: some View {
        VStack(spacing: 6) {
            if !cart.isEmpty {
                Text(cart.summary)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            Button(action: commit) {
                Text(cart.isEmpty ? "Eklemek için ürünlere dokun" : "\(cart.count) ürünü dolabıma ekle")
                    .contentTransition(.numericText())
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(cart.isEmpty)
            .accessibilityIdentifier("quick_commit")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .animation(Self.stepAnimation, value: cart)
    }

    // MARK: Actions

    private func portion(for product: QuickProduct, pantryUnits: [String: MeasureUnit]) -> DefaultPortion {
        if let picked = cart.selection(for: product) { return picked.portion }
        let existingUnit = pantryUnits[TextNormalizer.normalizeIngredient(product.name)]
        return DefaultPortions.step(for: product.name, category: product.category, unit: existingUnit)
    }

    private func plus(_ product: QuickProduct, units: [String: MeasureUnit]) {
        let step = self.portion(for: product, pantryUnits: units)
        withAnimation(Self.stepAnimation) {
            cart = cart.adding(product, portion: step)
        }
        plusTick += 1
    }

    private func minus(_ product: QuickProduct) {
        withAnimation(Self.stepAnimation) {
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

/// Illustrated product tile: tapping the picture adds a portion; once picked, a − amount +
/// stepper replaces the "+ 1 adet" hint.
struct QuickAddTile: View {
    let product: QuickProduct
    let selection: QuickSelection?
    let portion: DefaultPortion
    let onPlus: () -> Void
    let onMinus: () -> Void

    private var isPicked: Bool { selection != nil }

    var body: some View {
        VStack(spacing: 6) {
            Button(action: onPlus) {
                VStack(spacing: 6) {
                    IngredientThumbnail(normalizedName: product.name, category: product.category, size: 58)
                        .overlay(alignment: .topTrailing) {
                            if isPicked {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(Color.onTomato, Color.tomato)
                                    .offset(x: 6, y: -6)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                    Text(product.displayName)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 34, alignment: .top)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityLabel(product.displayName)
            .accessibilityValue(selection?.amountText ?? String(localized: "Eklenmedi"))
            .accessibilityHint("Dokununca \(portion.stepText) ekler")
            .accessibilityIdentifier("quick_\(product.slug)")

            stepper
                .frame(height: 34)
        }
        .padding(.top, 12)
        .padding(.bottom, 8)
        .padding(.horizontal, 6)
        .background(Color.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(isPicked ? Color.tomato : Color.rule.opacity(0.6), lineWidth: isPicked ? 1.5 : 0.5)
        )
    }

    @ViewBuilder
    private var stepper: some View {
        if let selection {
            HStack(spacing: 0) {
                stepButton("minus", label: String(localized: "\(product.displayName) azalt"), id: "quick_minus_\(product.slug)", action: onMinus)
                Text(selection.amountText)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.tomato)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .accessibilityHidden(true)
                stepButton("plus", label: String(localized: "\(product.displayName) artır"), id: "quick_plus_\(product.slug)", action: onPlus)
            }
            .background(Color.tomato.opacity(0.1), in: Capsule())
            .transition(.scale(scale: 0.85).combined(with: .opacity))
        } else {
            Text("+ \(portion.stepText)")
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
        }
    }

    private func stepButton(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.tomato)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
                .expandedHitArea(5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
