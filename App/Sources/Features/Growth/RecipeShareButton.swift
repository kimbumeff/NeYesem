import NeYesemCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// PNG share card as a `Transferable` item, so `ShareLink` sends the picture itself
/// (message + link travel in the share sheet's `message`).
struct RecipeShareImage: Transferable {
    let pngData: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in item.pngData }
            .suggestedFileName("ne-yesem-tarif.png")
    }
}

/// Toolbar-friendly share button for a recipe: card image + text + link. Until the card is
/// rendered (a few ms after appearing) it shares the text and link only.
struct RecipeShareButton: View {
    let recipe: Recipe

    @Environment(AppAnalytics.self) private var analytics
    @State private var rendered: Rendered?

    private struct Rendered {
        let recipeID: String
        let preview: Image
        let payload: RecipeShareImage
    }

    private var link: URL { GrowthLinks.recipe(id: recipe.id) }

    var body: some View {
        Group {
            if let rendered, rendered.recipeID == recipe.id {
                ShareLink(
                    item: rendered.payload,
                    subject: Text(recipe.title),
                    message: Text(RecipeShareRenderer.message(for: recipe)),
                    preview: SharePreview(recipe.title, image: rendered.preview)
                ) {
                    label
                }
            } else {
                ShareLink(
                    item: link,
                    subject: Text(recipe.title),
                    message: Text(RecipeShareRenderer.message(for: recipe))
                ) {
                    label
                }
            }
        }
        .simultaneousGesture(TapGesture().onEnded {
            analytics.log(.shareRecipe(id: recipe.id))
        })
        .accessibilityLabel("Tarifi paylaş")
        .accessibilityIdentifier("recipe_share")
        .task(id: recipe.id) {
            // Let the screen appear first; rendering a 1080×1350 card takes a moment.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            renderCard()
        }
    }

    private var label: some View {
        Image(systemName: "square.and.arrow.up")
            .foregroundStyle(Color.ink)
    }

    private func renderCard() {
        guard let image = RecipeShareRenderer.render(recipe), let png = image.pngData() else { return }
        rendered = Rendered(recipeID: recipe.id, preview: Image(uiImage: image), payload: RecipeShareImage(pngData: png))
    }
}
