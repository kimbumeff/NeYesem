import DeviceCheck
import FirebaseAppCheck
import FirebaseCore
import Foundation

/// Firebase App Check: only genuine copies of the app may call Firebase AI Logic.
/// Call `AppCheckSetup.install()` right before `FirebaseApp.configure()`; afterwards it has no effect.
enum AppCheckSetup {
    static func install() {
        #if targetEnvironment(simulator) || DEBUG
        // Prints a debug token to the console on first launch; register it in
        // Firebase console → App Check → Apps → Manage debug tokens.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        AppCheck.setAppCheckProviderFactory(NeYesemAppCheckProviderFactory())
        #endif
    }
}

/// App Attest on real devices, DeviceCheck as a fallback where App Attest is unsupported.
final class NeYesemAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        if DCAppAttestService.shared.isSupported {
            return AppAttestProvider(app: app)
        }
        return DeviceCheckProvider(app: app)
    }
}
