import SwiftUI

/// Cooking timers: the ones running in cooking mode on the phone, plus quick 5/10/15/20 minute
/// timers started right here (with a haptic and a notification when they end).
struct WatchTimersView: View {
    @Environment(WatchKitchenModel.self) private var model

    private let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

    var body: some View {
        List {
            if !model.phoneTimers.isEmpty {
                Section {
                    ForEach(model.phoneTimers) { timer in
                        WatchTimerRow(timer: timer, now: model.now, tint: WatchPalette.saffron, onRemove: nil)
                    }
                } header: {
                    Label("Ocakta", systemImage: "flame.fill")
                        .foregroundStyle(WatchPalette.saffron)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            if !model.quickTimers.isEmpty {
                Section {
                    ForEach(model.quickTimers) { timer in
                        WatchTimerRow(timer: timer, now: model.now, tint: WatchPalette.tomato) {
                            model.removeQuickTimer(timer)
                        }
                    }
                } header: {
                    Text("Hızlı zamanlayıcılar")
                        .foregroundStyle(WatchPalette.tomato)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            Section {
                quickGrid
            } header: {
                Text("Yeni zamanlayıcı")
                    .foregroundStyle(WatchPalette.inkSoft)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .navigationTitle("Zamanlayıcı")
        .containerBackground(WatchPalette.saffron.opacity(0.3).gradient, for: .navigation)
        .accessibilityIdentifier("watch.timers.list")
    }

    private var quickGrid: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(WatchKitchenModel.quickMinutes, id: \.self) { minutes in
                Button {
                    model.startQuickTimer(minutes: minutes)
                } label: {
                    VStack(spacing: 0) {
                        Text("\(minutes)")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                        Text("dk")
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(WatchPalette.paper)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        LinearGradient(
                            colors: [WatchPalette.tomato, WatchPalette.tomatoDeep],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(minutes) dakikalık zamanlayıcı başlat")
                .accessibilityIdentifier("watch.timers.quick.\(minutes)")
            }
        }
        .listRowBackground(Color.clear)
    }
}

struct WatchTimerRow: View {
    let timer: WatchTimerInfo
    let now: Date
    let tint: Color
    /// nil for phone timers (they are controlled in cooking mode).
    let onRemove: (() -> Void)?

    private var remaining: Int { timer.remaining(at: now) }
    private var isDone: Bool { remaining == 0 }

    var body: some View {
        HStack(spacing: 10) {
            ring
            VStack(alignment: .leading, spacing: 1) {
                Text(WatchFormat.countdown(remaining))
                    .font(.system(isDone ? .headline : .title3, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(isDone ? WatchPalette.tomato : WatchPalette.ink)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(WatchPalette.inkSoft)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: isDone ? "checkmark" : "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WatchPalette.ink)
                        .frame(width: 28, height: 28)
                        .background(WatchPalette.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isDone ? "Zamanlayıcıyı kapat" : "Zamanlayıcıyı iptal et")
                .accessibilityIdentifier("watch.timers.remove.\(timer.id)")
            }
        }
        .listRowBackground(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(WatchPalette.card)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(timer.title), \(WatchFormat.spokenCountdown(remaining))")
        .accessibilityIdentifier("watch.timers.row.\(timer.id)")
    }

    private var subtitle: String {
        if !timer.isRunning && !timer.isFinished && remaining > 0 {
            return "\(timer.title) · Duraklatıldı"
        }
        return timer.title
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.25), lineWidth: 4)
            Circle()
                .trim(from: 0, to: timer.progress(at: now))
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: isDone ? "bell.fill" : "timer")
                .font(.caption2)
                .foregroundStyle(tint)
        }
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
    }
}
