import NeYesemCore
import SwiftUI

/// The AI Chef's recipe, shown with the regular recipe detail (which already offers
/// "Pişirmeye başla") plus the AI label (AI_SPEC §20), save and retry.
/// Must be pushed inside a NavigationStack (ChefView does this).
struct ChefResultView: View {
    @Environment(KitchenStore.self) private var store
    let recipe: Recipe
    /// Goes back to the form and asks the AI again with the same request.
    let onRetry: () -> Void
    /// Closes the whole AI Şef sheet.
    let onClose: () -> Void

    private var isSaved: Bool { store.isSaved(recipe) }

    var body: some View {
        RecipeDetailView(recipe: recipe)
            .safeAreaInset(edge: .top, spacing: 0) { aiBanner }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.ink)
                    }
                    .accessibilityLabel("Kapat")
                    .accessibilityIdentifier("chef_close")
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(action: onRetry) {
                        Label("Yeniden dene", systemImage: "arrow.clockwise")
                            .labelStyle(.titleAndIcon)
                    }
                    .foregroundStyle(Color.ink)
                    .accessibilityIdentifier("chef_retry")
                    Spacer()
                    Button {
                        store.saveAIRecipe(recipe)
                    } label: {
                        Label(
                            isSaved ? "Kaydedildi" : "Tarifi kaydet",
                            systemImage: isSaved ? "checkmark" : "bookmark"
                        )
                        .labelStyle(.titleAndIcon)
                        .fontWeight(.semibold)
                    }
                    .foregroundStyle(isSaved ? Color.olive : Color.tomato)
                    .disabled(isSaved)
                    .accessibilityIdentifier("chef_save")
                }
            }
            .sensoryFeedback(.success, trigger: isSaved)
    }

    /// Text interpolation (not `Text + Text`, deprecated in iOS 26) keeps the label bold and ink-dark.
    private var aiLabel: Text {
        Text("AI tarafından oluşturuldu")
            .fontWeight(.semibold)
            .foregroundStyle(Color.ink)
    }

    private var aiBanner: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 28, height: 28)
                .background(
                    Circle().fill(LinearGradient(colors: [Color.plum, Color.tomato],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                )
            Text("\(aiLabel) · Malzemeleri ve pişirme süresini kontrol et.")
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(
            LinearGradient(colors: [Color.plum.opacity(0.12), Color.saffron.opacity(0.1)],
                           startPoint: .leading, endPoint: .trailing)
                .background(Color.card)
        )
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.rule).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_ai_banner")
    }
}
