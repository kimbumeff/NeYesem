import NeYesemCore
import SwiftUI

/// The moving picture above a cooking step (docs/design/screens/cooking-step-visuals.md): flat
/// hairline props drawn for the step's action around the one real picture, the ingredient the
/// step is about. Loops while the step is on screen; still (the action's end frame) under Reduce
/// Motion, in the background and in UI tests. Decorative: hidden from VoiceOver.
struct StepVisualView: View {
    let visual: StepVisual
    let recipe: Recipe
    /// 0…1 while the step's timer runs; drawn as a ring on the resting plate.
    var timerProgress: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// UI tests photograph the end frame; a running display link would also keep the app busy.
    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    private var isStill: Bool {
        reduceMotion || Self.isUITesting || visual.action == .still
    }

    /// The first subject with artwork, else the dish itself.
    static func subjectAsset(for visual: StepVisual, in recipe: Recipe) -> String? {
        for name in visual.subjects {
            if let asset = Illustration.ingredient(name) { return asset }
        }
        return Illustration.recipe(recipe)
    }

    /// False for a still step with no picture at all (AI recipes without artwork): nothing to show.
    static func hasContent(_ visual: StepVisual, in recipe: Recipe) -> Bool {
        visual.action != .still || subjectAsset(for: visual, in: recipe) != nil
    }

    var body: some View {
        let asset = Self.subjectAsset(for: visual, in: recipe)
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isStill || scenePhase != .active)) { timeline in
            let phase = isStill
                ? visual.action.restingPhase
                : (timeline.date.timeIntervalSinceReferenceDate / visual.action.loopDuration)
                    .truncatingRemainder(dividingBy: 1)
            Canvas { context, size in
                let subject = asset.map { context.resolve(Image($0)) }
                let scene = StepScene(unit: min(size.width, size.height), subject: subject,
                                      phase: phase, timerProgress: timerProgress)
                context.translateBy(x: (size.width - scene.unit) / 2, y: (size.height - scene.unit) / 2)
                scene.draw(visual.action, in: &context)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension CookAction {
    /// One loop of the action's picture (s). Slow and calm; whisking is the only quick one.
    var loopDuration: Double {
        switch self {
        case .whisk: return 1.0
        case .boil, .char: return 1.6
        case .drain: return 1.8
        case .grate, .flip: return 2.0
        case .saute: return 2.2
        case .chop, .stir, .add, .season: return 2.4
        case .peel, .dough, .plate: return 2.6
        case .simmer, .oven, .melt: return 3.0
        case .rest: return 4.0
        case .still: return 1.0
        }
    }

    /// The frame shown without motion: the end state of the action (sliced, in the pan, plated).
    var restingPhase: Double {
        switch self {
        case .chop: return 0.88
        case .add: return 0.62
        case .plate: return 0.8
        case .melt: return 0.4
        case .peel: return 0.7
        case .flip: return 0.9
        case .grate: return 0.5
        default: return 0.25
        }
    }
}
