import SwiftUI

struct AIChefView: View {
    @StateObject private var viewModel = AIChefViewModel()
    @State private var showingPreferences = false
    @State private var showingRecipeDetail = false
    @State private var selectedRecipe: Recipe?

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("AI Chef")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Kişiselleştirilmiş tarif önerileri")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                // Quick action buttons
                HStack(spacing: 16) {
                    Button(action: {
                        viewModel.generateRecipe(query: "Hızlı yemek (30 dakikadan az)")
                    }) {
                        VStack {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.orange)
                            Text("Hızlı")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button(action: {
                        viewModel.generateRecipe(query: "Düşük kalori")
                    }) {
                        VStack {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.red)
                            Text("Düşük Kalori")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button(action: {
                        viewModel.generateRecipe(query: "Vejetaryen")
                    }) {
                        VStack {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.green)
                            Text("Vejetaryen")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal)

                // Custom query input
                VStack(alignment: .leading, spacing: 12) {
                    Text("Özel İstek")
                        .font(.headline)

                    HStack {
                        TextField("Örneğin: '20 dakikada farklı bir şey yapmak istiyorum'", text: $viewModel.customQuery)
                            .textFieldStyle(.roundedBorder)

                        Button(action: {
                            viewModel.generateRecipe(query: viewModel.customQuery)
                        }) {
                            Text("Oluştur")
                                .font(.headline)
                                .foregroundColor(.white)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 16)
                                .background(Color.blue)
                                .cornerRadius(8)
                        }
                        .disabled(viewModel.isGenerating || viewModel.customQuery.isEmpty)
                    }
                }
                .padding(.horizontal)

                // Generated recipe display
                if let recipe = viewModel.generatedRecipe {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("AI Tarifi")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "wand.and.stars")
                                    .foregroundColor(.blue)
                                Text("AI tarafından oluşturuldu")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                            }

                            Text(recipe.title)
                                .font(.title2)
                                .fontWeight(.semibold)

                            Text(recipe.summary)
                                .font(.body)
                                .foregroundColor(.secondary)

                            HStack {
                                Label("\(recipe.cookingTimeMinutes) dk", systemImage: "clock")
                                Spacer()
                                Label("\(recipe.servings) kişi", systemImage: "person.2")
                                Spacer()
                                Label(recipe.difficulty.rawValue, systemImage: "nosign")
                                    .foregroundColor(getDifficultyColor(recipe.difficulty))
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)

                            // Ingredients
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Malzemeler")
                                    .font(.headline)

                                ForEach(recipe.ingredients) { ingredient in
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green)
                                        Text(ingredient.name)

                                        Spacer()

                                        if let quantity = ingredient.quantity, let unit = ingredient.unit {
                                            Text("\(quantity, specifier: "%.0f") \(unit)")
                                                .font(.subheadline)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }

                            // Instructions
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Yapılışı")
                                    .font(.headline)

                                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("\(index + 1).")
                                            .font(.body)
                                            .foregroundColor(.secondary)

                                        Text(step)
                                            .font(.body)
                                    }
                                }
                            }
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .cornerRadius(12)
                        .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)

                        // Action buttons
                        HStack(spacing: 12) {
                            Button(action: {
                                // Add to shopping list or save recipe
                                viewModel.saveRecipe(recipe)
                            }) {
                                HStack {
                                    Image(systemName: "bookmark.fill")
                                    Text("Tarifi Kaydet")
                                }
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .cornerRadius(10)
                            }

                            Button(action: {
                                selectedRecipe = recipe
                                showingRecipeDetail = true
                            }) {
                                HStack {
                                    Image(systemName: "cart.fill")
                                    Text("Alışveriş Listesine Ekle")
                                }
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.green)
                                .cornerRadius(10)
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                if viewModel.isGenerating {
                    ProgressView("AI tarifi oluşturuluyor...")
                        .padding()
                }

                Spacer()
            }
            .padding()
            .navigationTitle("AI Chef")
            .sheet(isPresented: $showingPreferences) {
                PreferencesView()
            }
            .sheet(isPresented: $showingRecipeDetail) {
                if let recipe = selectedRecipe {
                    RecipeDetailView(recipe: recipe)
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingPreferences = true
                    }) {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
        }
    }

    private func getDifficultyColor(_ difficulty: Difficulty) -> Color {
        switch difficulty {
        case .easy: return .green
        case .medium: return .orange
        case .hard: return .red
        }
    }
}

final class AIChefViewModel: ObservableObject {
    @Published private(set) var generatedRecipe: Recipe?
    @Published private(set) var isGenerating = false
    @Published private(set) var errorMessage: String?

    @Published private(set) var preferences: UserPreferences = UserPreferences()

    @Published private(set) var savedRecipes: [Recipe] = []

    private let mockInventory: [String: Double] = [
        "domates": 5,
        "yumurta": 6,
        "peynir": 300, // gram
        "zeytinyagi": 2, // yemek kaşığı
        "tuz": 10, // çay kaşığı
        "kara biber": 5, // çay kaşığı
        "pul biber": 3, // çay kaşığı
        "sebze": 2, // adet
        "biber": 2, // adet
        "soğan": 4, // adet
        "konzentre domates": 200, // ml
        "kıyma": 500, // gram
        "spaghetti": 400, // gram
        "yoğurt": 400, // gram
        "hindistancevizi": 5, // adet
        "makarna": 500, // gram
        "kizartmayı": 100, // ml
        "un": 200, // gram
        "süt": 1000, // ml
        "krema": 200, // ml
        "krem": 100, // gram
        "mayonez": 100, // gram
        "hardal": 50, // gram
        "keçup": 100, // ml
        "zeytin": 10, // adet
        "baharat": 20, // gram
        "ninem": 5, // çay kaşığı
        "kimyon": 5, // çay kaşığı
        "defne yaprağı": 5, // adet
        "karabiber": 10, // gram
        "zencefil": 10, // gram
        "tarçın": 10, // gram
        "kakao": 50, // gram
        "şeker": 200, // gram
        "mayzena": 50, // gram
        "toz şeker": 100, // gram
        "kakao tozu": 30, // gram
        "vanilya": 5, // ml
        "nar ekşisi": 30, // ml
        "limon": 3, // adet
        "nar": 2, // adet
        "elma": 4, // adet
        "muz": 5, // adet
        "portakal": 3, // adet
        "çilek": 200, // gram
        "üzüm": 200, // gram
        "kivi": 3, // adet
        "ananas": 0.5, // adet (yarım)
        "mango": 2, // adet
        "avokado": 2, // adet
        "spanak": 100, // gram
        "roka": 50, // gram
        "marul": 1, // baş
        "maydanoz": 30, // gram
        "kişniş": 30, // gram
        "nöna": 30, // gram
        "defne": 10, // yaprak
        "kimyon": 10, // gram
        "koruğe": 10, // yaprak
        "bardak": 2, // litres
        "kase": 5, // adet
        "tabak": 10, // adet
        "bamboo": 1, // adet
        "çatal": 5, // adet
        "kasik": 10, // adet
        "bıçak": 3, // adet
        "tencere": 2, // adet
        "tava": 3, // adet
        "fırın": 1, // adet
        "blender": 1, // adet
        "mikser": 1, // adet
    ]

    @Published var customQuery: String = ""

    func generateRecipe(query: String) {
        isGenerating = true
        errorMessage = nil

        // Simulate AI processing delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            // Generate a recipe based on the query and available inventory
            self.generatedRecipe = self.generateMockRecipe(for: query)
            self.isGenerating = false
        }
    }

    func saveRecipe(_ recipe: Recipe) {
        if !savedRecipes.contains(where: { $0.id == recipe.id }) {
            savedRecipes.append(recipe)
        }
    }

    private func generateMockRecipe(for query: String) -> Recipe {
        // In a real implementation, this would call an AI service
        // For demo purposes, we'll return a relevant recipe based on the query

        let normalizedQuery = query.lowercased()

        if normalizedQuery.contains("hızlı") || normalizedQuery.contains("30 dakika") {
            return Recipe(
                id: UUID(),
                title: "Hızlı Yoğurtlu Hindistancevizi",
                summary: "5 dakikada hazırlanacak, soğuk ve tatlı lezzet",
                ingredients: [
                    RecipeIngredient(name: "Yoğurt", normalizedName: "yoğurt", quantity: 200, unit: "gram"),
                    RecipeIngredient(name: "Hindistancevizi", normalizedName: "hindistancevizi", quantity: 2, unit: "yatay dilim"),
                    RecipeIngredient(name: "Bal", normalizedName: "bal", quantity: 1, unit: "yemek kaşığı", optional: true),
                    RecipeIngredient(name: "Ceviz", normalizedName: "ceviz", quantity: 5, unit: "adet", optional: true)
                ],
                steps: [
                    "Hindistancevizi yuvarlaklara doğrayın.",
                    "Yoğurdu bir kabın içine alın, üzerine hindistancevizi yerleştirin.",
                    "İsterseniz bal drizzleleyin ve ceviz serpiştirin.",
                    "Buzluğa 5 dakika bekletin ve servis yapın."
                ],
                cookingTimeMinutes: 5,
                servings: 1,
                difficulty: .easy,
                category: .tatli,
                imageName: "hizli_yogurtlu_hindistancevizi"
            )
        } else if normalizedQuery.contains("düşük") || normalizedQuery.contains("kalori") {
            return Recipe(
                id: UUID(),
                title: "Sebzeli Yoğurtlu Çoban Salata",
                summary: "Proteinlü ve düşük kalori bir salata",
                ingredients: [
                    RecipeIngredient(name: "Yoğurt", normalizedName: "yoğurt", quantity: 150, unit: "gram"),
                    RecipeIngredient(name: "Salatalık", normalizedName: "salatalık", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Domates", normalizedName: "domates", quantity: 2, unit: "adet"),
                    RecipeIngredient(name: "Soğan", normalizedName: "soğan", quantity: 0.25, unit: "adet"),
                    RecipeIngredient(name: "Yeşil biber", normalizedName: "yeşil biber", quantity: 0.25, unit: "adet"),
                    RecipeIngredient(name: "Maydanoz", normalizedName: "maydanoz", quantity: 10, unit: "gram"),
                    RecipeIngredient(name: "Zeytinyağı", normalizedName: "zeytinyağı", quantity: 1, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Limon suyu", normalizedName: "limon_suyu", quantity: 1, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Tuz", normalizedName: "tuz", quantity: 0.25, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Karabiber", normalizedName: "kara biber", quantity: 0.25, unit: "çay kaşığı")
                ],
                steps: [
                    "Salatalık, domates, soğan ve yeşil biberi ince ince doğrayın.",
                    "Maydanozü ince ince choplayın.",
                    "Tüm sebzeleri bir süzilere alın.",
                    "Yoğurdu, zeytinyağı, limon suyu, tuz ve karabiberi bir kapta karıştırın.",
                    "Yoğurt karışımını sebze üzerine döküp hafifçe karıştırın.",
                    "Servis yapın, soğuk olarak tüketin."
                ],
                cookingTimeMinutes: 10,
                servings: 2,
                difficulty: .easy,
                category: .salata,
                imageName: "sebzeli_yogurtlu_coban_salata"
            )
        } else if normalizedQuery.contains("vejetaryen") {
            return Recipe(
                id: UUID(),
                title: "Kırmızı Biberli Mercimek Köftesi",
                summary: "Proteinlü ve doyurucu vejetarian lezzet",
                ingredients: [
                    RecipeIngredient(name: "Kırmızı mercimek", normalizedName: "kirmizi mercimek", quantity: 1, unit: "bardak"),
                    RecipeIngredient(name: "Soğan", normalizedName: "soğan", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Kırmızı biber", normalizedName: "kirmizi biber", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Un", normalizedName: "un", quantity: 2, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Zeytinyağı", normalizedName: "zeytinyağı", quantity: 2, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Tuz", normalizedName: "tuz", quantity: 1, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Karabiber", normalizedName: "kara biber", quantity: 0.5, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Körükü", normalizedName: "koruk", quantity: 0.5, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Maydanoz", normalizedName: "maydanoz", quantity: 10, unit: "gram")
                ],
                steps: [
                    "Mercimeği iyice yıkayın ve süzün.",
                    "Sebzeleri ince ince doğrayın.",
                    "Tavada zeytinyağını ısıtın, soğan ve biberi ekleyip 5 dakika sofrõ edin.",
                    "Mercimeği, un, tuz, karabiber ve koruğu ekleyip iyice karıştırın.",
                    "Karışımı topaklar şeklinde yapın.",
                    "Tavada hafif yağlanmış yüzeyde her iki yanını 3-4 dakika kızartın.",
                    "Maydanozla serpiştirin ve servis yapın."
                ],
                cookingTimeMinutes: 25,
                servings: 4,
                difficulty: .medium,
                category: .anaYemek,
                imageName: "kirmizi_biberli_mercimek_köftesi"
            )
        } else {
            // Default recipe based on available inventory
            return Recipe(
                id: UUID(),
                title: "Sebze Omlet",
                summary: "Hafif ve poşet kahvaltı seçeneği",
                ingredients: [
                    RecipeIngredient(name: "Yumurta", normalizedName: "yumurta", quantity: 3, unit: "adet"),
                    RecipeIngredient(name: "Domates", normalizedName: "domates", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Yeşil biber", normalizedName: "yeşil biber", quantity: 0.5, unit: "adet"),
                    RecipeIngredient(name: "Soğan", normalizedName: "soğan", quantity: 0.25, unit: "adet"),
                    RecipeIngredient(name: "Peynir", normalizedName: "peynir", quantity: 50, unit: "gram", optional: true),
                    RecipeIngredient(name: "Zeytinyağı", normalizedName: "zeytinyağı", quantity: 1, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Tuz", normalizedName: "tuz", quantity: 0.25, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Karabiber", normalizedName: "kara biber", quantity: 0.25, unit: "çay kaşığı")
                ],
                steps: [
                    "Sebzeleri ince ince doğrayın.",
                    "Tavada zeytinyağını ısıtın, sebzeleri ekleyip 2-3 dakika sofrõ edin.",
                    "Yumurtaları bir kabta çırpın, tuz ve karabiberi ekleyin.",
                    "Yumurtayı sebze üzerine döküp hafifçe kaynatın.",
                    "Altı tuttuktan sonra peyniri ekleyin (opsiyonel).",
                    "Yarım ovalık katlayıp servis yapın."
                ],
                cookingTimeMinutes: 10,
                servings: 1,
                difficulty: .easy,
                category: .kahvalti,
                imageName: "sebze_omlet"
            )
        }
    }
}

struct PreferencesView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var viewModel: AIChefViewModel

    @State private var dietaryPreferences: Set<DietaryPreference> = []
    @State private var dislikedIngredients: [String] = []
    @State private var allergies: [String] = []
    @State private var defaultServings: Int = 2
    @State private var preferredCookingTime: Int = 30

    var body: some View {
        NavigationView {
            Form {
                Section("Diyet Tercihleri") {
                    ForEach(DietaryPreference.allCases, id: \.self) { preference in
                        Toggle(preference.rawValue, isOn: Binding(
                            get: { dietaryPreferences.contains(preference) },
                            set: { isOn in
                                if isOn {
                                    dietaryPreferences.insert(preference)
                                } else {
                                    dietaryPreferences.remove(preference)
                                }
                            }
                        ))
                    }
                }

                Section("Alerjiler") {
                    TextField("Alerjen (örn: fistik, laktóz)", text: Binding(
                        get: { allergies.joined(separator: ", ") },
                        set: { newValue in
                            allergies = newValue
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        }
                    ))
                }

                Section("Sevilmeyen Malzemeler") {
                    TextField("Sevilmeyen malzeme", text: Binding(
                        get: { dislikedIngredients.joined(separator: ", ") },
                        set: { newValue in
                            dislikedIngredients = newValue
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        }
                    ))
                }

                Section("Varsayılan Ayarlar") {
                    Stepper("Porsiyon: \(defaultServings)", value: $defaultServings, in: 1...10)
                    Stepper("Maks. Süre (dk): \(preferredCookingTime)", value: $preferredCookingTime, in: 5...120, step: 5)
                }

                Button("Kaydet") {
                    // Save preferences to view model
                    // In a real app, this would save to Firebase/Firestore
                    dismiss()
                }
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Tercihler")
            .navigationBarItems(
                leading: Button("İptal") { dismiss() }
            )
        }
    }
}

enum DietaryPreference: String, CaseIterable {
    case vegetarian = "Vejetaryen"
    case vegan = "Vegan"
    case glutenFree = "Glütensiz"
    case lactoseFree = "Laktozsuz"
    case lowCarb = "Düşük Karbonhidrat"
    case lowFat = "Düşük Yağ"
    case highProtein = "Yüksek Protein"
}