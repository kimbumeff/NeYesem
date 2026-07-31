import SwiftUI

struct RecipesView: View {
    @StateObject private var viewModel = RecipesViewModel()
    @State private var selectedTab = 0

    var body: some View {
        NavigationView {
            VStack {
                Picker("Seçenekler", selection: $selectedTab) {
                    Text("Dolabımdakilerle").tag(0)
                    Text("1 Malzeme Al").tag(1)
                    Text("Tüm Tarifler").tag(2)
                }
                .pickerStyle(.segmented)
                .padding()

                switch selectedTab {
                case 0:
                    RecipeListView(recipes: viewModel.availableRecipes, title: "Dolabımdakilerle")
                case 1:
                    RecipeListView(recipes: viewModel.oneMissingRecipes, title: "1 Malzeme Al")
                case 2:
                    RecipeListView(recipes: viewModel.allRecipes, title: "Tüm Tarifler")
                default:
                    EmptyView()
                }
            }
            .navigationTitle("Tarifler")
        }
    }
}

struct RecipeListView: View {
    let recipes: [Recipe]
    let title: String

    var body: some View {
        List {
            if recipes.isEmpty {
                emptyStateView
            } else {
                ForEach(recipes) { recipe in
                    NavigationLink(destination: RecipeDetailView(recipe: recipe)) {
                        RecipeCardView(recipe: recipe)
                    }
                }
            }
        }
        .navigationTitle(title)
        .listStyle(.plain)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "book")
                .font(.system(size: 50))
                .foregroundColor(.gray)

            Text("Henüz tarif yok")
                .font(.headline)

            switch title {
            case "Dolabımdakilerle":
                Text("Dolabınızda bulunan malzemelerle yapabileceğiniz tarif bulunamadı.")
            case "1 Malzeme Al":
                Text("Sadece bir malzeme alarak yapabileceğiniz tarif bulunamadı.")
            default:
                Text("Henüz eklenmiş tarif bulunmuyor.")
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }
}

final class RecipesViewModel: ObservableObject {
    @Published private(set) var allRecipes: [Recipe] = []
    @Published private(set) var availableRecipes: [Recipe] = [] // Dolabımdakilerle
    @Published private(set) var oneMissingRecipes: [Recipe] = [] // 1 Malzeme Al

    init() {
        loadSampleData()
        updateFilteredLists()
    }

    func loadSampleData() {
        // Sample recipe data
        allRecipes = [
            Recipe(
                id: UUID(),
                title: "Menemen",
                summary: "Klāsik Türk kahvaltısı",
                ingredients: [
                    RecipeIngredient(name: "Domates", normalizedName: "domates", quantity: 3, unit: "adet"),
                    RecipeIngredient(name: "Yumurta", normalizedName: "yumurta", quantity: 2, unit: "adet"),
                    RecipeIngredient(name: "Yeşil biber", normalizedName: "yeşil biber", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Zeytinyağı", normalizedName: "zeytinyağı", quantity: 2, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Tuz", normalizedName: "tuz", quantity: 1, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Karabiber", normalizedName: "kara biber", quantity: 0.5, unit: "çay kaşığı")
                ],
                steps: [
                    "Domatesleri ve biberleri küp küp doğrayın.",
                    "Tavada zeytinyağını ısıtın, doğramış olan sebzeleri ekleyin.",
                    "Sebzeler yumuşadığında yumurtaları kırıp üzerine ekleyin.",
                    "Tuz ve karabiber ile tatlandırın, yumurtalar kaynamaya başlayana kadar pişirin.",
                    "Servis yapın."
                ],
                cookingTimeMinutes: 15,
                servings: 2,
                difficulty: .easy,
                category: .kahvalti,
                imageName: "menemen"
            ),
            Recipe(
                id: UUID(),
                title: "Spaghetti Bolognese",
                summary: "İtalyen klasığı",
                ingredients: [
                    RecipeIngredient(name: "Spaghetti", normalizedName: "spaghetti", quantity: 200, unit: "gram"),
                    RecipeIngredient(name: "Kıyma", normalizedName: "kıyma", quantity: 250, unit: "gram"),
                    RecipeIngredient(name: "Domates sosu", normalizedName: "domates sosu", quantity: 200, unit: "ml"),
                    RecipeIngredient(name: "Soğan", normalizedName: "soğan", quantity: 1, unit: "adet"),
                    RecipeIngredient(name: "Sirke", normalizedName: "sirke", quantity: 1, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Zeytinyağı", normalizedName: "zeytinyağı", quantity: 2, unit: "yemek kaşığı"),
                    RecipeIngredient(name: "Tuz", normalizedName: "tuz", quantity: 1, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Karabiber", normalizedName: "kara biber", quantity: 0.5, unit: "çay kaşığı"),
                    RecipeIngredient(name: "Pul biber", normalizedName: "pul biber", quantity: 0.5, unit: "çay kaşığı")
                ],
                steps: [
                    "Spaghetti'yi paket talimatına göre haşlayın.",
                    "Tavarda zeytinyağını ısıtın, kıymayı ekleyin ve pembe olana kadar pişirin.",
                    "Soğanı incecik doğrayın, kıymaya ekleyin ve şeffaf olana kadar sofrẽ edin.",
                    "Domates sosu, sirke ve baharatları ekleyin, 10-15 dakika pişirin.",
                    "Haşlanan spaghettiyi sosla karıştırın, servis yapın."
                ],
                cookingTimeMinutes: 25,
                servings: 4,
                difficulty: .medium,
                category: .anaYemek,
                imageName: "spaghetti"
            ),
            Recipe(
                id: UUID(),
                title: "Yoğurtlu Hindistancevizi",
                summary: "Soğuk ve tatlı",
                ingredients: [
                    RecipeIngredient(name: "Yoğurt", normalizedName: "yoğurt", quantity: 200, unit: "gram"),
                    RecipeIngredient(name: "Hindistancevizi", normalizedName: "hindistancevizi", quantity: 2, unit: "yatay dilim")
                ],
                steps: [
                    "Hindistancevizi yuvarlaklara doğrayın.",
                    "Yoğurdu çorba kabına alın, üzerine hindistancevizi yerleştirin.",
                    "Buzluğa 10 dakika bekletin ve servis yapın."
                ],
                cookingTimeMinutes: 5,
                servings: 2,
                difficulty: .easy,
                category: .tatli,
                imageName: "yogurtlu_hindistancevizi"
            )
        ]
    }

    func updateFilteredLists() {
        // Clear existing filtered lists
        availableRecipes.removeAll()
        oneMissingRecipes.removeAll()

        // For each recipe, calculate how many ingredients are missing based on mock inventory
        for recipe in allRecipes {
            var missingCount = 0

            for ingredient in recipe.ingredients {
                // Check if ingredient exists in inventory with sufficient quantity
                if let availableQuantity = mockInventory[ingredient.normalizedName] {
                    if let neededQuantity = ingredient.quantity {
                        if availableQuantity < neededQuantity {
                            missingCount += 1
                        }
                    }
                    // If no specific quantity needed, consider it available
                } else {
                    // Ingredient not found in inventory
                    missingCount += 1
                }
            }

            // Categorize based on missing ingredients count
            if missingCount == 0 {
                availableRecipes.append(recipe)
            } else if missingCount == 1 {
                oneMissingRecipes.append(recipe)
            }
            // Recipes with 2+ missing ingredients don't go in either filtered list
        }

        // Sort each list by recipe name for consistent display
        availableRecipes.sort { $0.title < $1.title }
        oneMissingRecipes.sort { $0.title < $1.title }
    }

    // Mock inventory for demonstration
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
        "un": 200, // gram
        "süt": 1000, // ml
        "krema": 200, // ml
        "krem": 100, // gram
        "mayonez": 100, // gram
    ]
}

struct Recipe: Identifiable {
    let id: UUID
    let title: String
    let summary: String
    let ingredients: [RecipeIngredient]
    let steps: [String]
    let cookingTimeMinutes: Int
    let servings: Int
    let difficulty: Difficulty
    let category: Category
    let imageName: String
}

struct RecipeIngredient: Identifiable {
    let id: UUID
    let name: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?
}

enum Difficulty: String, CaseIterable {
    case easy = "Kolay"
    case medium = "Orta"
    case hard = "Zor"
}

enum Category: String, CaseIterable {
    case kahvalti = "Kahvaltı"
    case corba = "Çorba"
    case zeytinyagli = "Zeytinyağlı"
    case anaYemek = "Ana Yemek"
    case yanYemek = "Yan Yemek"
    case salata = "Salata"
    case atisirmalik = "Atıştırmalık"
    case tatli = "Tatlı"
    case icecek = "İçecek"
}

struct RecipeCardView: View {
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let imageName = recipe.imageName {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 120)
                    .cornerRadius(8)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 120)
                    .cornerRadius(8)
                    .overlay(
                        Image(systemName: "photo")
                            .font(.system(size: 30))
                            .foregroundColor(.gray)
                    )
            }

            Text(recipe.title)
                .font(.headline)
                .lineLimit(1)

            Text(recipe.summary)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)

            HStack {
                Label("\(recipe.cookingTimeMinutes) dk", systemImage: "clock")
                Spacer()
                Label("\(recipe.servings) kişilik", systemImage: "person.2")
            }
            .font(.caption)
            .foregroundColor(.secondary)

            // Show available/missing ingredients count
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text("\(recipe.availableIngredientsCount) malzemen var")
                    .font(.caption)
                Spacer()
                if recipe.missingIngredientsCount > 0 {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                    Text("\(recipe.missingIngredientsCount) malzeme eksik")
                        .font(.caption)
                }
            }
            .padding(.top, 4)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

// Extension to calculate available/missing ingredients (would use real inventory in production)
extension Recipe {
    var availableIngredientsCount: Int {
        // In a real app, this would compare with user's actual inventory
        // For demo, we'll return a fixed value
        return max(0, ingredients.count - 1)
    }

    var missingIngredientsCount: Int {
        // In a real app, this would compare with user's actual inventory
        // For demo, we'll return a fixed value
        return max(0, ingredients.count - availableIngredientsCount)
    }
}