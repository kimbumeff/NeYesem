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
                    }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Kapat")
                    .accessibilityIdentifier("chef_close")
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(action: onRetry) {
                        Text("Yeniden dene")
                    }
                    .buttonStyle(TextButtonStyle())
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
                    }
                    .buttonStyle(TextButtonStyle())
                    .disabled(isSaved)
                    .accessibilityIdentifier("chef_save")
                }
            }
            .sensoryFeedback(.success, trigger: isSaved)
    }

    /// Text interpolation (not `Text + Text`, deprecated in iOS 26) keeps the label semibold and ink.
    private var aiLabel: Text {
        Text("AI tarafından oluşturuldu")
            .fontWeight(.semibold)
            .foregroundStyle(Color.ink)
    }

    /// "AI TARİFİ" kicker + one disclosure line behind a 2pt cobalt leading rule (chef.md §Sonuç).
    /// No box, no gradient, no sparkle.
    private var aiBanner: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Space.s3) {
                Rule(.chef, axis: .vertical)
                VStack(alignment: .leading, spacing: Space.s1) {
                    Kicker(String(localized: "AI tarifi"), color: .cobalt)
                    Text("\(aiLabel) · Malzemeleri ve pişirme süresini kontrol et.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.s3)
            .screenMargin()
            Rule(.hair)
        }
        .background(Color.paper)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_ai_banner")
    }
}
