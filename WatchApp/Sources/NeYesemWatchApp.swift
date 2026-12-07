import SwiftUI

@main
struct NeYesemWatchApp: App {
    @State private var model = WatchKitchenModel()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(model)
                .task { model.start() }
        }
    }
}

/// Two vertical pages: the shopping list (Digital Crown scrolls it) and kitchen timers.
struct WatchRootView: View {
    @Environment(WatchKitchenModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            NavigationStack {
                WatchShoppingView()
            }
            NavigationStack {
                WatchTimersView()
            }
        }
        .tabViewStyle(.verticalPage)
        .tint(WatchPalette.tomato)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.becameActive()
            }
        }
    }
}
