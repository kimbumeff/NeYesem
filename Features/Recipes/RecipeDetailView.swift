import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Image
                if let imageName = recipe.imageName {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 250)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 250)
                        .overlay(
                            Image(systemName: "photo")
                                .font(.system(size: 50))
                                .foregroundColor(.gray)
                        )
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(recipe.title)
                        .font(.title)
                        .fontWeight(.bold)

                    Text(recipe.summary)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    (.subheadline)
                        .foregroundColor(.secondary)

                    HStack {
                        Label("\(recipe.cookingTimeMinutes) dk", systemImage: "clock")
                        Spacer()
                        Label("\(recipe.servings) porsiyon", systemImage: "person.2")
                        Spacer()
                        Label(recipe.difficulty.rawValue, systemImage: "nosign")
                            .foregroundColor(getDifficultyColor(recipe.difficulty))
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)

                    Divider()

                    // Ingredients
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Malzemeler")
                            .font(.headline)

                        ForEach(recipe.ingredients) { ingredient in
                            HStack {
                                Image(systemName: "circle")
                                    .font(.system(size: 10))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ingredient.name)
                                        .font(.body)

                                    HStack {
                                        if let quantity = ingredient.quantity, let unit = ingredient.unit {
                                            Text("\(quantity, specifier: "%.0f") \(unit)")
                                                .font(.subheadline)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Divider()

                    // Instructions
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Yapılışı")
                            .font(.headline)

                        ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .top) {
                                    Circle()
                                        .fill(Color.blue)
                                        .frame(width: 12, height: 12)

                                    Text("\(index + 1).")
                                        .font(.body)
                                        .foregroundColor(.secondary)
                                        .padding(.top, 4)

                                    Text(step)
                                        .font(.body)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .padding(.vertical)
        }
        .navigationTitle(recipe.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    // Add to favorites or meal plan
                }) {
                    Image(systemName: "heart")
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