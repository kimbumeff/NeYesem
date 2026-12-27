import NeYesemCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// PNG share card as a `Transferable` item, so `ShareLink` sends the picture itself
/// (the recipe text travels in the share sheet's `message`).
struct RecipeShareImage: Transferable {
    let pngData: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in item.pngData }
            .suggestedFileName("ne-yesem-tarif.png")
    }
}

/// Toolbar-friendly share button for a recipe: card image + recipe text. Until the card is
/// rendered (a few ms after appearing) it shares the text only.
struct RecipeShareButton: View {
    let recipe: Recipe

    @Environment(AppAnalytics.self) private var analytics
    @State private var rendered: Rendered?

    // Scaling servings and editing a saved recipe both preserve its identifier.
    // Check the same content key before presenting an image and when scheduling its render.
    private struct CardKey: Equatable {
        let recipe: Recipe
        let language: ContentLanguage
    }

    private struct Rendered {
        let key: CardKey
        let preview: Image
        let payload: RecipeShareImage
    }

    var body: some View {
        let key = CardKey(recipe: recipe, language: ContentLocale.current)
        let message = RecipeShareRenderer.message(for: recipe)
        Group {
            if let rendered, rendered.key == key {
                ShareLink(
                    item: rendered.payload,
                    subject: Text(verbatim: recipe.displayTitle),
                    message: Text(verbatim: message),
                    preview: SharePreview(recipe.displayTitle, image: rendered.preview)
                ) {
                    label
                }
            } else {
                ShareLink(
                    item: message,
                    subject: Text(verbatim: recipe.displayTitle)
                ) {
                    label
                }
            }
        }
        .simultaneousGesture(TapGesture().onEnded {
            analytics.log(.shareRecipe(id: recipe.id))
        })
        .accessibilityLabel(Text(verbatim: String(appLocalized: "Tarifi paylaş")))
        .accessibilityValue(Text(verbatim: String(message.prefix { !$0.isNewline })))
        .accessibilityIdentifier("recipe_share")
        .task(id: key) {
            // Let the screen appear first; rendering a 1080×1350 card takes a moment.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            renderCard(for: key)
        }
    }

    private var label: some View {
        Image(systemName: "square.and.arrow.up")
            .foregroundStyle(Color.ink)
    }

    private func renderCard(for key: CardKey) {
        guard let image = RecipeShareRenderer.render(key.recipe), let png = image.pngData() else { return }
        rendered = Rendered(key: key, preview: Image(uiImage: image), payload: RecipeShareImage(pngData: png))
    }
}
