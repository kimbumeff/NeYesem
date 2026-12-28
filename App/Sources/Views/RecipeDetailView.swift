import NeYesemCore
import SwiftUI
import UIKit

/// Recipe detail (docs/design/screens/recipe-detail.md): a square "sofra" image, the title in
/// Archivo on paper below it, a one-line fact line, the ingredient ledger (amount | name), the
/// numbered steps, a typographic nutrition table, notes and tags — ruled, no cards — and one
/// coral "Pişirmeye başla" bar pinned at the bottom.
struct RecipeDetailView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(RecipeLibrary.self) private var library
    let recipe: Recipe
    /// Where the recipe was opened from, for analytics ("home", "browse"…).
    var source: String = "detail"
    @State private var isCooking = false
    /// Step cooking mode opens at (tapping a step opens it there).
    @State private var cookingStartStep = 0
    @State private var addedMessage: String?
    @State private var isConfirmingRemoval = false
    /// Chosen servings; `nil` until the user changes it (then the recipe's own servings apply).
    @State private var chosenServings: Int?
    @State private var substitutionTarget: SubstitutionTarget?
    @State private var hasLoggedOpen = false
    @State private var screenWidth: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    /// iPad "open cookbook": image, title and ingredients left; steps and the rest right.
    private var isSpread: Bool {
        !typeSize.isAccessibilitySize
            && SpreadLayout.isSpread(sizeClass: horizontalSizeClass, width: screenWidth)
    }

    private var servings: Int {
        min(max(chosenServings ?? recipe.servings, RecipeServingsStepper.range.lowerBound),
            RecipeServingsStepper.range.upperBound)
    }

    private var servingsBinding: Binding<Int> {
        Binding(get: { servings }, set: { chosenServings = $0 })
    }

    /// The recipe with ingredient amounts for the chosen number of servings.
    private var scaledRecipe: Recipe { ServingScaler.scaled(recipe, to: servings) }

    private var match: RecipeMatch { store.match(for: scaledRecipe) }
    private var allergenConflicts: Set<Allergen> {
        AllergyGuard.allergens(in: recipe).intersection(store.preferences.allergies)
    }

    var body: some View {
        ScrollView {
            if isSpread {
                spreadContent
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    DetailSofraImage(recipe: recipe, photo: library.photo(for: recipe))
                    content
                }
            }
        }
        .readableContentWidth(SpreadLayout.contentWidth(isSpread: isSpread))
        .readsWidth($screenWidth)
        .paperBackground()
        .navigationTitle(recipe.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .confirmationDialog("Bu tarif silinsin mi?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                store.removeSavedRecipe(recipe)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .safeAreaInset(edge: .bottom) { startCookingBar.readableContentWidth() }
        .fullScreenCover(isPresented: $isCooking) {
            CookingModeView(recipe: scaledRecipe, startStep: cookingStartStep)
        }
        .sheet(item: $substitutionTarget) { SubstitutionsSheet(target: $0) }
        .onAppear {
            guard !hasLoggedOpen else { return }
            hasLoggedOpen = true
            analytics.log(.recipeOpened(id: recipe.id, source: source))
        }
        .reviewPromptOpportunity(trigger: isCooking, when: { cooking in !cooking })
        .alert(
            addedMessage ?? "",
            isPresented: Binding(get: { addedMessage != nil }, set: { if !$0 { addedMessage = nil } })
        ) {
            Button("Tamam", role: .cancel) {}
        }
    }

    /// ②–⑬ on paper, screen margins, section gaps; separation by rules only.
    private var content: some View {
        sectionColumn {
            preparationSections
            cookingSections
        }
    }

    /// iPad: ① and ②–⑧ on the left page, ⑨–⑬ on the right page.
    private var spreadContent: some View {
        SpreadColumns(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                DetailSofraImage(recipe: recipe, photo: library.photo(for: recipe))
                sectionColumn { preparationSections }
            }
        } trailing: {
            sectionColumn { cookingSections }
        }
    }

    /// ②–⑧ header, allergen warning, ingredients.
    @ViewBuilder
    private var preparationSections: some View {
        header
        if !allergenConflicts.isEmpty { allergenWarning }
        ingredientsSection
    }

    /// ⑨–⑬ steps, nutrition, technique, note, tags.
    @ViewBuilder
    private var cookingSections: some View {
        stepsSection
        if let nutrition = recipe.nutrition {
            RecipeNutritionCard(nutrition: nutrition, servings: servings)
        }
        RecipeTechniqueSection(recipe: recipe)
        RecipeNoteSection(recipe: recipe)
        let tags = RecipeTagCloud(recipe: recipe)
        if !tags.isEmpty { tags }
        SimilarRecipesRail(recipe: recipe)
    }

    /// Sections with screen margins and section gaps.
    private func sectionColumn<Sections: View>(@ViewBuilder _ sections: () -> Sections) -> some View {
        VStack(alignment: .leading, spacing: Theme.sectionGap) {
            sections()
        }
        .screenMargin()
        .padding(.top, Space.s5)
        .padding(.bottom, Space.s8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if !usesInlineActions {
            ToolbarItem(placement: .topBarTrailing) {
                RecipeLibraryToolbarItems(recipe: recipe)
            }
            ToolbarItem(placement: .topBarTrailing) {
                RecipeShareButton(recipe: scaledRecipe)
            }
        }
        if store.isSaved(recipe) {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Kayıtlı tariflerimden sil", role: .destructive) {
                        isConfirmingRemoval = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.ink)
                        .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
                }
                .accessibilityLabel("Diğer seçenekler")
            }
        }
    }

    /// ⑭ The screen's only coral fill, on plain paper with a top hairline.
    private var startCookingBar: some View {
        VStack(spacing: 0) {
            Rule(.hair)
            Button("Pişirmeye başla") {
                cookingStartStep = 0
                isCooking = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("start_cooking")
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .background(Color.paper.ignoresSafeArea())
    }

    // MARK: Header

    // iPad's tab bar can collapse custom toolbar content into an unusable overflow menu.
    private var usesInlineActions: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private var categoryLabels: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Kicker(kickerText)
            if recipe.isAiGenerated {
                Kicker(String(appLocalized: "AI tarifi"), color: .cobalt)
            }
        }
    }

    private var inlineActions: some View {
        HStack(spacing: Space.s2) {
            RecipeLibraryToolbarItems(recipe: recipe)
            RecipeShareButton(recipe: scaledRecipe)
                .buttonStyle(IconButtonStyle())
        }
    }

    /// ② kicker, ③ title, ④ summary, ⑤ fact line.
    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if usesInlineActions {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        categoryLabels.fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: Space.s2)
                        inlineActions
                    }
                    VStack(alignment: .leading) {
                        categoryLabels
                        inlineActions
                    }
                }
            } else {
                categoryLabels
            }
            Text(verbatim: recipe.displayTitle)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(1)
            if !recipe.displaySummary.isEmpty {
                Text(verbatim: recipe.displaySummary)
                    .typeStyle(.lede)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            }
            RecipeFactLine(recipe: scaledRecipe, extra: calorieFact, showsServings: true)
                .accessibilityIdentifier("recipe_fact_line")
        }
    }

    /// "≈ 350 kcal/porsiyon" right under the title (the full table stays further down).
    private var calorieFact: (text: String, isAccent: Bool)? {
        guard let value = recipe.nutrition?.kcal, value > 0 else { return nil }
        let kcal: Int = value
        return (text: String(appLocalized: "≈ \(kcal) kcal/porsiyon"), isAccent: false)
    }

    /// "KAHVALTI · EGE"
    private var kickerText: String {
        let category: String = recipe.category.displayName.localizedKey
        guard let region = recipe.region, region != .genel else { return category }
        return "\(category) · \(region.displayName.localizedKey)"
    }

    /// Coral leading rule + text, no box (recipe-detail.md "Alerjen çakışması").
    private var allergenWarning: some View {
        let substitutions = AllergyGuard.substitutions(in: recipe, avoiding: store.preferences.allergies)
        return VStack(alignment: .leading, spacing: Space.s2) {
            Text("Alerjen listendekileri içeriyor: \(allergenConflictNames)")
                .typeStyle(.callout)
                .fontWeight(.semibold)
                .foregroundStyle(Color.accent)
            ForEach(substitutions, id: \.self) { item in
                Text(verbatim: substitutionText(item))
                    .typeStyle(.meta)
                    .foregroundStyle(Color.ink)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.accent)
                .frame(width: Rule.heavyWidth)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var allergenConflictNames: String {
        allergenConflicts.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
    }

    private func substitutionText(_ item: AllergenSubstitution) -> String {
        let name: String = IngredientNames.display(item.ingredient)
        if let alternative = item.alternative {
            return String(appLocalized: "\(name) yerine \(alternative) kullanabilirsin.")
        }
        return String(appLocalized: "\(name) isteğe bağlı; koymadan yapabilirsin.")
    }

    // MARK: Ingredients

    private var ingredientHeading: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
            Text(verbatim: "01")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.accent)
                .accessibilityHidden(true)
            Text("Malzemeler")
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var servingControl: some View {
        RecipeServingsStepper(servings: servingsBinding, originalServings: recipe.servings)
    }

    /// ⑥ "01 Malzemeler  [− 2 +] kişi", MatchMark, ⑦ ledger, ⑧ "Eksik n malzemeyi listeye ekle".
    private var ingredientsSection: some View {
        let match = self.match
        let ingredients = match.recipe.ingredients
        let pantry = Set(store.inventory.map(\.normalizedName))
        return VStack(alignment: .leading, spacing: Space.s3) {
            // Measure the whole unit label before choosing a row. At standard text
            // sizes, "people" can otherwise be squeezed down to one letter per line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s3) {
                    ingredientHeading.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: Space.s2)
                    servingControl.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: Space.s3) {
                    ingredientHeading
                    servingControl
                }
            }
            if servings != recipe.servings {
                Button("Tarif \(recipe.servings) kişilik · sıfırla") {
                    chosenServings = recipe.servings
                }
                .buttonStyle(TextButtonStyle())
                .accessibilityIdentifier("servings_reset")
            }
            Rule(.hair)
            MatchMark(match: match, style: .large)
                .padding(.vertical, Space.s1)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(ingredients.enumerated()), id: \.offset) { index, ingredient in
                    ingredientLine(ingredient, match: match, pantry: pantry)
                    if index < ingredients.count - 1 {
                        Rule(.hair)
                    }
                }
            }
            .padding(.horizontal, Space.s4)
            .cardSurface()
            if !match.missing.isEmpty {
                addMissingButton(match)
            }
        }
    }

    private func ingredientLine(_ ingredient: RecipeIngredient, match: RecipeMatch, pantry: Set<String>) -> some View {
        let availability = state(of: ingredient, in: match)
        return VStack(alignment: .leading, spacing: 0) {
            IngredientRow(ingredient: ingredient, state: availability)
            if availability == .missing, let target = makeSubstitutionTarget(for: ingredient, pantry: pantry) {
                SubstitutionHintButton(target: target) { substitutionTarget = target }
                    .padding(.leading, IngredientRow.nameIndent)
            }
        }
        .padding(.vertical, Space.s2)
    }

    private func addMissingButton(_ match: RecipeMatch) -> some View {
        Button {
            let added: Int = store.addMissingToShopping(match)
            addedMessage = added > 0
                ? String(appLocalized: "\(added) malzeme alışveriş listene eklendi.")
                : String(appLocalized: "Eksik malzemeler zaten alışveriş listende.")
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text("Eksik \(match.missingCount) malzemeyi listeye ekle")
                Image(systemName: "arrow.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TextButtonStyle())
        .accessibilityIdentifier("add_missing_to_shopping")
    }

    // MARK: Steps

    /// ⑨ "HAZIRLANIŞI  5 adım  Şefe sor", then numbered steps; tapping one opens cooking mode there.
    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.s2) {
                Rule(.section)
                AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s2) {
                    Kicker(String(appLocalized: "Hazırlanışı"))
                        .accessibilityAddTraits(.isHeader)
                    Text("\(recipe.steps.count) adım")
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: Space.s2) }
                    NavigationLink {
                        ChefChatView(recipeTitle: recipe.title)
                    } label: {
                        Text("Şef'e sor")
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("recipe_ask_chef")
                }
            }
            if recipe.steps.isEmpty {
                Text("Bu tarifin adımları yok")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .padding(.vertical, Space.s3)
            } else {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    Button {
                        cookingStartStep = index
                        isCooking = true
                    } label: {
                        StepLedgerRow(number: index + 1, step: step, text: recipe.displayInstruction(at: index))
                    }
                    .buttonStyle(PressableRowStyle())
                    if index < recipe.steps.count - 1 {
                        Rule(.hair)
                    }
                }
            }
        }
    }

    /// Known swaps for a missing ingredient, or nil when there are none.
    private func makeSubstitutionTarget(for ingredient: RecipeIngredient, pantry: Set<String>) -> SubstitutionTarget? {
        let substitutions = Substitutions.substitutes(for: ingredient.name)
        guard !substitutions.isEmpty else { return nil }
        return SubstitutionTarget(ingredient: ingredient, substitutions: substitutions, pantry: pantry)
    }

    private func state(of ingredient: RecipeIngredient, in match: RecipeMatch) -> IngredientRow.Availability {
        if ingredient.isOptional { return .optional }
        if match.isOwned(ingredient) { return .owned }
        // Water and salt are assumed in every kitchen (RecipeMatcher.alwaysAvailable).
        let name = TextNormalizer.normalizeIngredient(ingredient.name)
        return Self.assumedNames.contains(name) ? .assumed : .missing
    }
}

extension RecipeDetailView {
    static let assumedNames: Set<String> = Set(RecipeMatcher().alwaysAvailable.map(TextNormalizer.normalizeIngredient))
}

// MARK: - Pieces

/// ① Edge-to-edge image (a square photo, or a 4:3 stage for cut-out art; no scrim, no text). While scrolling the first
/// `Motion.PlateTurn.scrollDistance` points the image turns up to `maxDegrees` (`Motion.plateTurn`);
/// it is slightly enlarged inside its square so the turned corners never show paper. Off under
/// Reduce Motion. Without artwork: a paper square with the placeholder plate.
private struct DetailSofraImage: View {
    let recipe: Recipe
    let photo: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Resting position in the scroll view, captured on first layout (depends on bar insets).
    @State private var restingMinY: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let minY = proxy.frame(in: .scrollView).minY
            let scrolled = max(0, (restingMinY ?? minY) - minY)
            let progress = reduceMotion ? 0 : min(scrolled / Motion.PlateTurn.scrollDistance, 1)
            artwork
                .frame(width: proxy.size.width, height: proxy.size.height)
                .scaleEffect(coverScale(progress: progress))
                .rotationEffect(.degrees(Motion.PlateTurn.maxDegrees * Double(progress)))
                .onAppear {
                    if restingMinY == nil { restingMinY = minY }
                }
        }
        // A photo fills a square; a cut-out floats in a wider, shorter stage so the title and the
        // first facts stay above the fold.
        .aspectRatio(photo == nil ? Self.cutoutAspect : 1, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .background {
            if photo == nil { KitchenLinen() }
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .screenMargin()
        .padding(.top, Space.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Tarif fotoğrafı"))
        .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder
    private var artwork: some View {
        if let photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
        } else if let name = Illustration.recipe(recipe) {
            // v3: the cut-out dish floats on paper and turns as the page scrolls.
            // AI recipes borrow a main ingredient's art: keep it small, it is not the dish.
            Image(name)
                .resizable()
                .scaledToFit()
                .padding(recipe.isAiGenerated ? Space.s16 : Space.s4)
                .objectShadow(1.2)
        } else {
            PlateImage(recipe: recipe, size: .l)
        }
    }

    /// Width / height of the stage for cut-out artwork.
    private static let cutoutAspect: CGFloat = 4 / 3

    /// Scale that keeps a square covered when turned by the current angle (cos θ + sin θ).
    private func coverScale(progress: CGFloat) -> CGFloat {
        let radians = Motion.PlateTurn.maxDegrees * Double(progress) * .pi / 180
        return CGFloat(cos(radians) + sin(radians))
    }
}

/// ⑨ One step: Archivo number, New York text with quantities/durations in coral, optional timer.
private struct StepLedgerRow: View {
    let number: Int
    let step: RecipeStep
    /// Step text in the app's language.
    let text: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.s2) {
                    numberText
                    texts
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    numberText
                        .frame(minWidth: Space.s8, alignment: .leading)
                    texts
                }
            }
        }
        .padding(.vertical, Space.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var numberText: some View {
        Text(verbatim: "\(number)")
            .typeStyle(.numeralM)
            .foregroundStyle(Color.ink)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(StepTextHighlighter.attributed(text, color: .accent))
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            if let seconds = step.timerSeconds {
                Label(String(appLocalized: "\(Int(max(1, seconds / 60))) dk"), systemImage: "timer")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.cobalt)
            }
        }
    }
}

/// ⑦ Ingredient line (v3, inside the ingredients card): hanging amount column (right-aligned) |
/// ingredient cut-out in a state ring | name; owned = olive ring + check, missing = dashed tomato
/// ring + underline (readable without colour).
struct IngredientRow: View {
    enum Availability { case owned, missing, optional, assumed }

    let ingredient: RecipeIngredient
    let state: Availability
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var amountWidth: CGFloat = IngredientRow.amountColumn

    /// Amount column width at the default size.
    static let amountColumn: CGFloat = 76
    /// Where the name column starts (amount column + gap), for hints placed under the name.
    static let nameIndent: CGFloat = amountColumn + Space.s3 + thumbSize + Space.s3
    /// Missing-ring diameter (matches `MatchMark` large dots).
    private static let markSize: CGFloat = 10
    /// The ingredient thumbnail ring and the art's scale inside it.
    private static let thumbSize: CGFloat = 38
    private static let thumbScale: CGFloat = 0.72

    init(ingredient: RecipeIngredient, state: Availability) {
        self.ingredient = ingredient
        self.state = state
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.s1) {
                    if let amount = IngredientAmountText(ingredient) {
                        amountView(amount, alignment: .leading)
                    }
                    HStack(alignment: .center, spacing: Space.s2) {
                        thumb
                        nameColumn
                        stateMark
                    }
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    Group {
                        if let amount = IngredientAmountText(ingredient) {
                            amountView(amount, alignment: .trailing)
                        } else {
                            Text(verbatim: " ")
                                .typeStyle(.callout)
                        }
                    }
                    .frame(width: amountWidth, alignment: .trailing)
                    thumb
                    nameColumn
                    Spacer(minLength: Space.s2)
                    stateMark
                }
            }
        }
        .padding(.vertical, Space.s1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityState)
    }

    private func amountView(_ amount: IngredientAmountText, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(verbatim: amount.primary)
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
            if let secondary = amount.secondary {
                Text(verbatim: secondary)
                    .typeStyle(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
        }
        .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .countTransition(value: amount)
    }

    /// The ingredient's cut-out in a ring: olive when it is in the pantry, dashed tomato when it
    /// is missing, a faint rule otherwise (the trailing mark repeats the state without colour).
    private var thumb: some View {
        PlateImage(ingredient: ingredient.name, size: .xs)
            .scaleEffect(Self.thumbScale)
            .frame(width: Self.thumbSize, height: Self.thumbSize)
            .overlay {
                switch state {
                case .owned:
                    Circle().strokeBorder(Color.olive, lineWidth: 2)
                case .missing:
                    Circle().strokeBorder(Color.accent, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                case .optional, .assumed:
                    Circle().strokeBorder(Color.rule, lineWidth: 1)
                }
            }
            .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[VerticalAlignment.center] + Space.s1 }
            .accessibilityHidden(true)
    }

    private var nameColumn: some View {
        VStack(alignment: .leading, spacing: Space.s1 / 2) {
            Text(verbatim: ingredient.localizedName)
                .underline(state == .missing, color: Color.accent)
                .typeStyle(.body)
                .foregroundStyle(state == .optional ? Color.inkSoft : Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let details {
                Text(verbatim: details)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var stateMark: some View {
        switch state {
        case .owned:
            Image(systemName: "checkmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.olive)
                .accessibilityHidden(true)
        case .missing:
            Circle()
                .strokeBorder(Color.accent, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                .frame(width: Self.markSize, height: Self.markSize)
                .accessibilityHidden(true)
        case .optional:
            Text("İsteğe bağlı")
                .typeStyle(.caption)
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
        case .assumed:
            EmptyView()
        }
    }

    /// Recipe note ("olgun") and listed alternatives ("ya da Biber") under the name.
    private var details: String? {
        var parts: [String] = []
        if let note = ingredient.displayNote, !note.isEmpty { parts.append(note) }
        if !ingredient.alternatives.isEmpty {
            let alternatives: String = ingredient.alternatives.map { IngredientNames.display($0) }.joined(separator: ", ")
            parts.append(String(appLocalized: "ya da \(alternatives)"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var accessibilityState: String {
        switch state {
        case .owned: return String(appLocalized: "Dolabında var")
        case .missing: return String(appLocalized: "Eksik")
        case .optional: return String(appLocalized: "İsteğe bağlı")
        case .assumed: return String(appLocalized: "Mutfağında var sayılır")
        }
    }
}
