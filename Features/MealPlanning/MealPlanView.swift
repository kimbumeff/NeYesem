// Importers/Callers: MainTabView.swift (new Meal Planning tab), RecipesView.swift (Add to Meal Plan)
// Affected API: MealPlanViewModel, MealPlanService, Recipe
// Data Schemas: MealPlan, MealType, Recipe
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

import SwiftUI

struct MealPlanView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var inventoryViewModel: InventoryViewModel
    @EnvironmentObject var recipesViewModel: RecipesViewModel
    @StateObject private var viewModel: MealPlanViewModel
    @State private var showingRecipePicker = false

    init(viewModel: MealPlanViewModel? = nil) {
        let vm: MealPlanViewModel
        if let viewModel = viewModel {
            vm = viewModel
        } else {
            vm = MealPlanViewModel(authManager: AuthManager.shared)
        }
        _viewModel = StateObject(wrappedValue: vm)
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Week Navigation Header
                weekNavigationHeader
                    .padding(.horizontal)
                    .padding(.top, AppSpacing.medium)

                // Week View
                ScrollView {
                    LazyVStack(spacing: AppSpacing.medium) {
                        ForEach(weekDates, id: \.self) { date in
                            DayMealPlanView(
                                date: date,
                                meals: viewModel.mealPlansForDate(date),
                                onAddMeal: { mealType in
                                    viewModel.showAddSheet(for: date, mealType: mealType)
                                    showingRecipePicker = true
                                },
                                onTapMeal: { mealPlan in
                                    // Future: navigate to recipe detail
                                }
                            )
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, AppSpacing.xxLarge)
                }

                // Empty state when no meals for the week
                if viewModel.mealPlans.isEmpty && !viewModel.isLoading {
                    emptyStateView
                }
            }
            .background(AppColor.background)
            .navigationTitle("Yemek Planı")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: { viewModel.thisWeek() }) {
                            Label("Bu Hafta", systemImage: "calendar.badge.clock")
                        }
                        Button(action: { exportShoppingList() }) {
                            Label("Alışveriş Listesi Oluştur", systemImage: "cart.badge.plus")
                        }
                        Button(action: { shareWeekPlan() }) {
                            Label("Haftayı Paylaş", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(AppFont.title3)
                            .foregroundColor(AppColor.primary)
                    }
                    .accessibilityLabel("Daha fazla seçenek")
                    .accessibilityIdentifier("menu_meal_plan_options")
                }
            }
            .sheet(isPresented: $showingRecipePicker) {
                RecipePickerView(
                    recipes: recipesViewModel.filteredRecipes,
                    onSelect: { recipe in
                        viewModel.selectRecipe(recipe)
                        viewModel.addMealPlan()
                    }
                )
                .environmentObject(recipesViewModel)
            }
            .sheet(isPresented: $viewModel.showingAddSheet) {
                AddMealPlanSheet(viewModel: viewModel)
            }
            .alert(item: Binding<AlertItem?>(
                get: { viewModel.errorMessage.map { AlertItem(message: $0) } },
                set: { _ in viewModel.errorMessage = nil }
            )) { alertItem in
                Alert(title: Text("Hata"), message: Text(alertItem.message), dismissButton: .default(Text("Tamam")))
            }
            .onAppear {
                viewModel.fetchMealPlansForWeek(containing: viewModel.selectedDate)
                viewModel.startListening()
            }
            .onDisappear {
                viewModel.stopListening()
            }
            .accessibilityIdentifier("screen_meal_plan")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(AppColor.primary)
    }

    // MARK: - Week Navigation Header

    private var weekNavigationHeader: some View {
        HStack {
            Button(action: { viewModel.previousWeek() }) {
                Image(systemName: "chevron.left")
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.primary)
            }
            .accessibilityLabel("Önceki hafta")
            .accessibilityIdentifier("button_previous_week")

            Spacer()

            VStack(spacing: 2) {
                Text(weekRangeString)
                    .font(AppFont.headline)
                    .foregroundColor(AppColor.label)
                Text("\(weekDates.count) gün")
                    .font(AppFont.caption1)
                    .foregroundColor(AppColor.secondaryLabel)
            }

            Spacer()

            Button(action: { viewModel.nextWeek() }) {
                Image(systemName: "chevron.right")
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.primary)
            }
            .accessibilityLabel("Sonraki hafta")
            .accessibilityIdentifier("button_next_week")
        }
        .padding(.vertical, AppSpacing.small)
    }

    private var weekRangeString: String {
        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)?.start ?? viewModel.selectedDate
        let endOfWeek = calendar.date(byAdding: .day, value: 6, to: startOfWeek) ?? startOfWeek

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateFormat = "d MMM"

        return "\(formatter.string(from: startOfWeek)) - \(formatter.string(from: endOfWeek))"
    }

    private var weekDates: [Date] {
        let calendar = Calendar.current
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)?.start ?? viewModel.selectedDate
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: startOfWeek) }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 60))
                .foregroundColor(AppColor.secondaryLabel)

            Text("Henüz yemek planınız yok")
                .font(AppFont.title3)
                .foregroundColor(AppColor.label)

            Text("Haftalık yemek planınızı oluşturmak için herhangi bir güne tıklayın ve tarif seçin.")
                .font(AppFont.body)
                .foregroundColor(AppColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button(action: {
                viewModel.showAddSheet(for: Date(), mealType: .lunch)
                showingRecipePicker = true
            }) {
                Label("İlk Yemeği Planla", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(AppColor.primary)
            .accessibilityIdentifier("button_create_first_meal_plan")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // MARK: - Actions

    private func exportShoppingList() {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)?.start ?? viewModel.selectedDate
        let items = viewModel.generateShoppingList(for: weekStart)
    }

    private func shareWeekPlan() {
        // Share week plan as text/image
    }
}

// MARK: - Day Meal Plan View

struct DayMealPlanView: View {
    let date: Date
    let meals: [MealPlan]
    let onAddMeal: (MealType) -> Void
    let onTapMeal: (MealPlan) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // Day Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dayString)
                        .font(AppFont.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(AppColor.label)
                    Text(dateString)
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)
                }
                Spacer()
                if meals.isEmpty {
                    Text("Boş")
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.tertiaryLabel)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppColor.secondaryBackground)
                        .cornerRadius(AppRadius.small)
                }
            }
            .padding(.horizontal, AppSpacing.small)

            // Meal Slots
            ForEach(MealType.allCases) { mealType in
                MealSlotView(
                    mealType: mealType,
                    mealPlan: meals.first { $0.mealType == mealType },
                    onAdd: { onAddMeal(mealType) },
                    onTap: { mp in onTapMeal(mp) }
                )
            }
        }
        .padding()
        .background(AppColor.background)
        .cornerRadius(AppRadius.large)
        .shadow(color: Color.black.opacity(0.05), radius: 3, x: 0, y: 1)
    }

    private var dayString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date).capitalized
    }

    private var dateString: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateFormat = "d MMMM"
        return formatter.string(from: date)
    }
}

// MARK: - Meal Slot View

struct MealSlotView: View {
    let mealType: MealType
    let mealPlan: MealPlan?
    let onAdd: () -> Void
    let onTap: (MealPlan) -> Void

    var body: some View {
        Group {
            if let mealPlan = mealPlan {
                mealPlanCard(mealPlan)
            } else {
                emptyMealSlot
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: mealPlan != nil)
    }

    private func mealPlanCard(_ mealPlan: MealPlan) -> some View {
        Button(action: { onTap(mealPlan) }) {
            HStack(spacing: AppSpacing.medium) {
                // Meal Type Icon
                Image(systemName: mealType.iconName)
                    .font(AppFont.title3)
                    .foregroundColor(Color(mealType.color))
                    .frame(width: 36, height: 36)
                    .background(Color(mealType.color).opacity(0.15))
                    .cornerRadius(AppRadius.small)

                // Meal Info
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(mealType.displayName)
                            .font(AppFont.caption1)
                            .fontWeight(.medium)
                            .foregroundColor(Color(mealType.color))

                        if mealPlan.isCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(AppFont.caption1)
                                .foregroundColor(.green)
                        }
                    }

                    if let recipe = mealPlan.recipe {
                        Text(recipe.title)
                            .font(AppFont.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(AppColor.label)
                            .lineLimit(1)
                    }

                    HStack(spacing: AppSpacing.medium) {
                        if let recipe = mealPlan.recipe {
                            Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                                .font(AppFont.caption2)
                                .foregroundColor(AppColor.secondaryLabel)
                            Label("\(mealPlan.servings) porsiyon", systemImage: "person.2")
                                .font(AppFont.caption2)
                                .foregroundColor(AppColor.secondaryLabel)
                        }
                        Text(mealType.timeRange)
                            .font(AppFont.caption2)
                            .foregroundColor(AppColor.tertiaryLabel)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(AppFont.caption1)
                    .foregroundColor(AppColor.tertiaryLabel)
            }
            .padding()
            .background(AppColor.background)
            .cornerRadius(AppRadius.medium)
            .shadow(color: Color.black.opacity(0.03), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("meal_slot_\(mealType.rawValue)")
    }

    private var emptyMealSlot: some View {
        Button(action: onAdd) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: mealType.iconName)
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.tertiaryLabel)
                    .frame(width: 36, height: 36)
                    .background(AppColor.secondaryBackground)
                    .cornerRadius(AppRadius.small)

                VStack(alignment: .leading, spacing: 2) {
                    Text(mealType.displayName)
                        .font(AppFont.caption1)
                        .fontWeight(.medium)
                        .foregroundColor(AppColor.secondaryLabel)
                    Text("Tarif eklemek için dokunun")
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.tertiaryLabel)
                }

                Spacer()

                Image(systemName: "plus.circle.fill")
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.primary)
            }
            .padding()
            .background(AppColor.secondaryBackground)
            .cornerRadius(AppRadius.medium)
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.medium)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    .foregroundColor(AppColor.primary.opacity(0.3))
            )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel("\(mealType.displayName) için tarif ekle")
        .accessibilityIdentifier("button_add_meal_\(mealType.rawValue)")
    }
}

// MARK: - Recipe Picker View

struct RecipePickerView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var recipesViewModel: RecipesViewModel
    let recipes: [Recipe]
    let onSelect: (Recipe) -> Void

    @State private var searchText = ""
    @State private var selectedDietTags: Set<DietTag> = []

    var filteredRecipes: [Recipe] {
        var result = recipes

        if !searchText.isEmpty {
            result = result.filter { recipe in
                recipe.title.localizedCaseInsensitiveContains(searchText) ||
                recipe.ingredients.contains { $0.name.localizedCaseInsensitiveContains(searchText) }
            }
        }

        if !selectedDietTags.isEmpty {
            result = result.filter { recipe in
                let recipeTags = Set(recipe.dietTags)
                return selectedDietTags.isSubset(of: recipeTags)
            }
        }

        return result
    }

    var body: some View {
        NavigationView {
            VStack {
                // Search Bar
                SearchBar(text: $searchText, placeholder: "Tarif ara...")
                    .padding(.horizontal)

                // Diet Filter Chips
                if !DietTag.allCases.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: AppSpacing.small) {
                            ForEach(DietTag.allCases, id: \.self) { tag in
                                FilterChip(
                                    title: tag.rawValue,
                                    isSelected: selectedDietTags.contains(tag)
                                ) {
                                    if selectedDietTags.contains(tag) {
                                        selectedDietTags.remove(tag)
                                    } else {
                                        selectedDietTags.insert(tag)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }

                // Recipe List
                List(filteredRecipes) { recipe in
                    Button(action: {
                        onSelect(recipe)
                        dismiss()
                    }) {
                        HStack(spacing: AppSpacing.medium) {
                            if let imageName = recipe.imageName {
                                Image(imageName)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 60)
                                    .cornerRadius(AppRadius.medium)
                            } else {
                                Image(systemName: "photo")
                                    .font(.system(size: 24))
                                    .foregroundColor(AppColor.tertiaryLabel)
                                    .frame(width: 60, height: 60)
                                    .background(AppColor.secondaryBackground)
                                    .cornerRadius(AppRadius.medium)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(recipe.title)
                                    .font(AppFont.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(AppColor.label)
                                    .lineLimit(1)

                                HStack(spacing: AppSpacing.medium) {
                                    Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                                        .font(AppFont.caption2)
                                        .foregroundColor(AppColor.secondaryLabel)
                                    Label("\(recipe.servings) porsiyon", systemImage: "person.2")
                                        .font(AppFont.caption2)
                                        .foregroundColor(AppColor.secondaryLabel)
                                }

                                if !recipe.dietTags.isEmpty {
                                    HStack(spacing: 4) {
                                        ForEach(recipe.dietTags.prefix(3), id: \.self) { tag in
                                            Text(tag.rawValue)
                                                .font(AppFont.caption2)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(AppColor.primary.opacity(0.1))
                                                .foregroundColor(AppColor.primary)
                                                .cornerRadius(AppRadius.small)
                                        }
                                    }
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, AppSpacing.xSmall)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .listStyle(PlainListStyle())
            }
            .navigationTitle("Tarif Seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("İptal") { dismiss() }
                }
            }
            .accessibilityIdentifier("screen_recipe_picker")
        }
        .accessibilityIdentifier("sheet_recipe_picker")
    }
}

// MARK: - Add Meal Plan Sheet

struct AddMealPlanSheet: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: MealPlanViewModel
    @State private var servings: Int = 1
    @State private var notes: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Tarih ve Öğün")) {
                    HStack {
                        Text("Tarih")
                        Spacer()
                        Text(viewModel.selectedDate.formatted(date: .abbreviated, time: .omitted))
                            .foregroundColor(AppColor.secondaryLabel)
                    }
                    HStack {
                        Text("Öğün")
                        Spacer()
                        Text(viewModel.selectedMealType.displayName)
                            .foregroundColor(AppColor.secondaryLabel)
                    }
                }

                Section(header: Text("Tarif")) {
                    if let recipe = viewModel.selectedRecipe {
                        HStack {
                            Text(recipe.title)
                                .font(AppFont.body)
                                .foregroundColor(AppColor.label)
                            Spacer()
                            Button("Değiştir") {
                                viewModel.showingRecipePicker = true
                            }
                            .font(AppFont.caption1)
                            .foregroundColor(AppColor.primary)
                        }

                        HStack(spacing: AppSpacing.medium) {
                            Label("\(recipe.cookTimeMinutes) dk", systemImage: "clock")
                            Label("\(recipe.servings) porsiyon", systemImage: "person.2")
                        }
                        .font(AppFont.caption1)
                        .foregroundColor(AppColor.secondaryLabel)
                    } else {
                        Button(action: {
                            viewModel.showingRecipePicker = true
                        }) {
                            Label("Tarif Seç", systemImage: "plus.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppColor.primary)
                    }
                }

                Section(header: Text("Porsiyon")) {
                    Stepper("\(servings) porsiyon", value: $servings, in: 1...20)
                }

                Section(header: Text("Notlar")) {
                    TextField("Not ekleyin (isteğe bağlı)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Yemek Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("İptal") {
                        dismiss()
                        viewModel.resetSelection()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kaydet") {
                        viewModel.selectedServings = servings
                        viewModel.notes = notes
                        viewModel.addMealPlan()
                        dismiss()
                    }
                    .disabled(viewModel.selectedRecipe == nil)
                }
            }
        }
        .accessibilityIdentifier("sheet_add_meal_plan")
    }
}

// MARK: - Supporting Views

struct SearchBar: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(AppColor.tertiaryLabel)
            TextField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(AppColor.tertiaryLabel)
                }
            }
        }
        .padding(AppSpacing.medium)
        .background(AppColor.secondaryBackground)
        .cornerRadius(AppRadius.medium)
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.caption1)
                .fontWeight(.medium)
                .padding(.horizontal, AppSpacing.medium)
                .padding(.vertical, AppSpacing.xSmall)
                .background(isSelected ? AppColor.primary : AppColor.secondaryBackground)
                .foregroundColor(isSelected ? .white : AppColor.label)
                .cornerRadius(AppRadius.medium)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct AlertItem: Identifiable {
    let id = UUID()
    let message: String
}

// MARK: - Previews

struct MealPlanView_Previews: PreviewProvider {
    static var previews: some View {
        MealPlanView()
            .environmentObject(AuthManager.shared)
            .environmentObject(InventoryViewModel(authManager: AuthManager.shared))
            .environmentObject(RecipesViewModel(inventoryViewModel: InventoryViewModel(authManager: AuthManager.shared)))
    }
}