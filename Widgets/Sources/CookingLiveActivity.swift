import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen + Dynamic Island presentation of a cooking-mode timer (roadmap #57).
struct CookingLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CookingTimerAttributes.self) { context in
            CookingLockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Color.wPaper)
                .activitySystemActionForegroundColor(Color.wInk)
                .widgetURL(NeYesemDeepLink.cooking.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.state.stepLabel)
                            .font(.system(.caption, design: .rounded, weight: .semibold))
                            .lineLimit(1)
                    } icon: {
                        Image(systemName: CookingTimerFace.symbol(context.state, isStale: context.isStale))
                    }
                    .foregroundStyle(Color.wSaffron)
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CookingTimerFace(state: context.state, isStale: context.isStale)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: 96, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.recipeTitle)
                        .font(.system(.subheadline, design: .serif, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.stepText)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: CookingTimerFace.symbol(context.state, isStale: context.isStale))
                    .foregroundStyle(Color.wSaffron)
            } compactTrailing: {
                CookingTimerFace(state: context.state, isStale: context.isStale)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.wSaffron)
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: CookingTimerFace.symbol(context.state, isStale: context.isStale))
                    .foregroundStyle(Color.wSaffron)
            }
            .widgetURL(NeYesemDeepLink.cooking.url)
            .keylineTint(Color.wSaffron)
        }
    }
}

/// Countdown text: live while running, frozen while paused, "Bitti" once done.
struct CookingTimerFace: View {
    let state: CookingTimerAttributes.ContentState
    let isStale: Bool

    var body: some View {
        Group {
            if state.phase == .finished || (isStale && state.phase == .running) {
                Text("Bitti")
            } else if state.phase == .paused {
                Text(Self.clock(state.pausedRemaining))
            } else {
                Text(timerInterval: state.countdownRange, countsDown: true)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
    }

    static func symbol(_ state: CookingTimerAttributes.ContentState, isStale: Bool) -> String {
        if state.phase == .finished || (isStale && state.phase == .running) { return "bell.fill" }
        return state.phase == .paused ? "pause.fill" : "timer"
    }

    static func clock(_ seconds: Int) -> String {
        let value = max(seconds, 0)
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

struct CookingLockScreenView: View {
    let attributes: CookingTimerAttributes
    let state: CookingTimerAttributes.ContentState
    let isStale: Bool

    private var isDone: Bool { state.phase == .finished || (isStale && state.phase == .running) }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .fill(isDone ? Color.wTomato : Color.wSaffron)
                Image(systemName: CookingTimerFace.symbol(state, isStale: isStale))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.white)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(attributes.recipeTitle)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(Color.wInk)
                    .lineLimit(1)
                Text(state.stepLabel)
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.wTomato)
                    .lineLimit(1)
                Text(state.stepText)
                    .font(.caption)
                    .foregroundStyle(Color.wInkSoft)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                CookingTimerFace(state: state, isStale: isStale)
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .foregroundStyle(isDone ? Color.wTomato : Color.wInk)
                    .frame(maxWidth: 110, alignment: .trailing)
                Text(isDone ? "Süre doldu" : (state.phase == .paused ? "Duraklatıldı" : "kaldı"))
                    .font(.caption2)
                    .foregroundStyle(Color.wInkSoft)
            }
        }
        .padding(16)
        .accessibilityElement(children: .combine)
    }
}
