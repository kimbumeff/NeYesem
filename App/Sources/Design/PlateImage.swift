import NeYesemCore
import SwiftUI

/// Plate sizes (docs/design/SYSTEM.md §3.6). Diameters at the default text size; plates grow with
/// Dynamic Type up to `Plate.maxScale`.
enum Plate {
    /// 40: shopping row, chat ingredient mention.
    case xs
    /// 56: pantry row, counter shelf item.
    case s
    /// 72: recipe row.
    case m
    /// 160: Chef suggestion, planner day, iPad list header.
    case l
    /// Fills the width it is offered (1:1). The screen places and bleeds it (Home masthead,
    /// iPad detail); the component does not.
    case hero

    /// Largest Dynamic Type growth of fixed plates.
    static let maxScale: CGFloat = 1.3

    var diameter: CGFloat? {
        switch self {
        case .xs: return 40
        case .s: return 56
        case .m: return 72
        case .l: return 160
        case .hero: return nil
        }
    }
}

/// A dish or ingredient on a circular plate. Resolves artwork through `Illustration`; without
/// artwork it draws the placeholder plate (1pt `ruleStrong` ring + the title's initial in
/// Archivo `title2`, `inkSoft`). Always hidden from VoiceOver: the row/title carries the name.
///
/// Transitional (SYSTEM.md §3.6): the current flat `recipe-<id>` / `ing-<slug>` illustrations are
/// shown inside the circle, `scaledToFill`. The photo set will replace the assets, not this API.
struct PlateImage: View {
    private enum Source {
        case recipe(Recipe)
        case ingredient(String)
        case asset(String?)
    }

    private let source: Source
    private let title: String
    let size: Plate
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    init(recipe: Recipe, size: Plate) {
        self.source = .recipe(recipe)
        self.title = recipe.title
        self.size = size
    }

    /// `normalizedName` as stored on pantry/shopping items (looked up via `Illustration.ingredient`).
    init(ingredient normalizedName: String, size: Plate) {
        self.source = .ingredient(normalizedName)
        self.title = normalizedName
        self.size = size
    }

    /// An explicit asset name (or `nil` for the placeholder) with the title used for the initial.
    init(assetName: String?, title: String, size: Plate) {
        self.source = .asset(assetName)
        self.title = title
        self.size = size
    }

    var body: some View {
        Group {
            if let diameter = size.diameter {
                let scaled = diameter * min(max(textScale, 1), Plate.maxScale)
                plate.frame(width: scaled, height: scaled)
            } else {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { plate }
            }
        }
        .accessibilityHidden(true)
    }

    private var plate: some View {
        ZStack {
            if let name = assetName {
                Image(name)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .strokeBorder(Color.ruleStrong, lineWidth: 1)
                Text(verbatim: initial)
                    .typeStyle(.title2)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(Space.s1)
            }
        }
        .clipShape(Circle())
    }

    private var assetName: String? {
        switch source {
        case .recipe(let recipe): return Illustration.recipe(recipe)
        case .ingredient(let name): return Illustration.ingredient(name)
        case .asset(let name): return name
        }
    }

    private var initial: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "" }
        return String(first).uppercased(with: AppLocale.locale)
    }
}
