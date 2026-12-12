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

/// A dish or ingredient as a cut-out object (SYSTEM.md §v3): the transparent `recipe-<id>` /
/// `ing-<slug>` artwork, `scaledToFit`, with a soft warm shadow and no clipping. Without artwork
/// it draws the placeholder plate (1pt `ruleStrong` ring + the title's initial, `inkSoft`).
/// Always hidden from VoiceOver: the row/title carries the name.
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
        self.title = recipe.displayTitle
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

    @ViewBuilder
    private var plate: some View {
        if let name = assetName {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                Image(name)
                    .resizable()
                    .scaledToFit()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .shadow(color: Color.shadowWarm.opacity(Self.contactOpacity), radius: side * 0.015, x: 0, y: side * 0.015)
                    .shadow(color: Color.shadowWarm.opacity(Self.dropOpacity), radius: side * 0.05, x: 0, y: side * 0.05)
            }
        } else {
            ZStack {
                Circle()
                    .strokeBorder(Color.ruleStrong, lineWidth: 1)
                Text(verbatim: initial)
                    .typeStyle(.title2)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(Space.s1)
            }
            .clipShape(Circle())
        }
    }

    /// Two-layer object shadow, scaled with the object (tight contact + soft drop).
    private static let contactOpacity: Double = 0.18
    private static let dropOpacity: Double = 0.22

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
