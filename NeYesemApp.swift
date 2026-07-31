import SwiftUI
import FirebaseCore
import FirebaseAuth

@main
struct NeYesemApp: App {
    // Initialize Firebase
    init() {
        FirebaseApp.configure()
    }

    @StateObject private var authViewModel = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if authViewModel.user != nil {
                    MainView()
                } else {
                    // Show a loading indicator while attempting silent sign-in
                    ProgressView("Signing in...")
                        .onAppear {
                            authViewModel.signInAnonymously()
                        }
                }
            }
        }
    }
}