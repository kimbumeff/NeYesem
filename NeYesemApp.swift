import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseCrashlytics
import FirebaseMessaging
import FirebaseAppCheck
import UserNotifications

// Importers/Callers: None (App entry point)
// Affected API: AuthManager, NotificationService, MainTabView
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

@main
struct NeYesemApp: App {
    @StateObject private var authManager = AuthManager.shared
    @StateObject private var notificationService = NotificationService.shared

    init() {
        // Initialize Firebase App Check with DeviceCheck provider (production)
        #if DEBUG
        let providerFactory = AppCheckDebugProviderFactory()
        #else
        let providerFactory = DeviceCheckProviderFactory()
        #endif
        AppCheck.setAppCheckProviderFactory(providerFactory)

        FirebaseApp.configure()
        Crashlytics.crashlytics()

        // Check notification permission and request if not determined
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                NotificationService.shared.requestAuthorization()
            }
        }

        // Attempt silent sign-in (anonymously) if not already signed in
        Auth.auth().addStateDidChangeListener { _, user in
            if user == nil {
                Auth.auth().signInAnonymously { _, error in
                    if let error = error {
                        print("Anonymous sign-in error: \(error.localizedDescription)")
                    } else {
                        print("Anonymous sign-in succeeded")
                    }
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(authManager)
                .environmentObject(notificationService)
        }
    }
}