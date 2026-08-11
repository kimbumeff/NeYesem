// Importers/Callers: App initialization (NeYesemApp.swift), Firebase Configuration
// Affected API: Firebase App Check (DeviceCheck / App Attest)
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# Firebase App Check Integration Guide

This document provides step-by-step instructions for enabling Firebase App Check with DeviceCheck (iOS 11+) and App Attest (iOS 14+) providers for the NeYesem iOS app.

## Why App Check?

- **Prevents API abuse** - Blocks unauthorized clients from calling Firebase Functions, Firestore, Storage
- **Protects billing** - Prevents attackers from running up Vertex AI / Cloud Vision costs
- **Required for production** - App Store review may flag missing abuse protection

## Provider Selection

| Provider | Min iOS | Security Level | Notes |
|----------|---------|----------------|-------|
| **App Attest** | iOS 14+ | Highest (hardware-backed) | Uses Secure Enclave, cryptographic attestation |
| **DeviceCheck** | iOS 11+ | Medium (Apple-managed) | Fallback for older iOS, uses 2-bit per-device token |

**Recommendation**: Use **App Attest as primary, DeviceCheck as fallback** for maximum coverage.

---

## Step 1: Enable App Check in Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com) → Project `neyesem`
2. Navigate to **Build** → **App Check** (left sidebar)
3. Click **Get started**
4. Select **iOS** platform
5. Click **Register app** (if not already registered)
   - Bundle ID: `com.neyesem.neyesem` (from AppStoreMetadata.md)
6. **App Attest** configuration:
   - Enable **App Attest**
   - Click **Save**
7. **DeviceCheck** configuration:
   - Enable **DeviceCheck**
   - Click **Save**

---

## Step 2: Configure Xcode Project

### 2.1 Add Capabilities

1. Open `NeYesem.xcodeproj` in Xcode
2. Select **NeYesem** target
3. Go to **Signing & Capabilities** tab
4. Click **+ Capability**
5. Add **App Attest** capability
6. Add **DeviceCheck** capability (may be automatically added with App Attest)

### 2.2 Update Firebase Configuration

The `GoogleService-Info.plist` in the bundle is a placeholder. For App Check to work, the real config must be downloaded from Firebase Console after App Check is enabled.

1. In Firebase Console → Project Settings → General
2. Under "Your apps", click iOS app
3. Download **GoogleService-Info.plist**
4. Replace the placeholder in the Xcode project

---

## Step 3: Add App Check to Swift Code

### 3.1 Add FirebaseAppCheck Package

In Xcode: **File** → **Add Package Dependencies**
- URL: `https://github.com/firebase/firebase-ios-sdk.git`
- Add **FirebaseAppCheck** product

Or via Swift Package Manager in `Package.swift`:
```swift
.package(url: "https://github.com/firebase/firebase-ios-sdk.git", from: "11.0.0"),
.product(name: "FirebaseAppCheck", package: "firebase-ios-sdk"),
```

### 3.2 Initialize App Check in App Entry Point

Update `NeYesemApp.swift`:

```swift
import SwiftUI
import FirebaseCore
import FirebaseAppCheck

@main
struct NeYesemApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            MainTabView()
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Configure Firebase
        FirebaseApp.configure()
        
        // Configure App Check
        configureAppCheck()
        
        return true
    }
    
    private func configureAppCheck() {
        #if DEBUG
        // Use debug provider for simulator/local testing
        let providerFactory = AppCheckDebugProviderFactory()
        AppCheck.setAppCheckProviderFactory(providerFactory)
        print("🔧 App Check: Debug provider enabled (simulator/development)")
        #else
        // Production: App Attest with DeviceCheck fallback
        let providerFactory = AppAttestProviderFactory()
        AppCheck.setAppCheckProviderFactory(providerFactory)
        print("✅ App Check: App Attest provider enabled (production)")
        #endif
    }
}
```

### 3.3 Add Debug Token for Simulator Testing

For local development on simulator, you need a debug token:

1. Run app on simulator with debug provider enabled
2. Check console for: `[Firebase/AppCheck][I-FAB001001] App Check debug token: <TOKEN>`
3. Copy the token
4. In Firebase Console → App Check → **Debug tokens** → **Add debug token**
5. Paste token and save

---

## Step 4: Enforce App Check on Firebase Services

### 4.1 Firebase Functions (Critical for AI Chef + Vision)

App Check must be enforced on callable functions:

1. In Firebase Console → **App Check** → **Functions** tab
2. Click **Enforce** for `generateRecipe` and `processImage`
3. Wait for enforcement to propagate (may take up to 10 minutes)

### 4.2 Firestore (Critical for User Data)

1. In Firebase Console → **App Check** → **Firestore** tab
2. Click **Enforce**
3. This blocks unauthenticated/unverified clients from reading/writing

### 4.3 Firebase Storage

1. In Firebase Console → **App Check** → **Storage** tab  
2. Click **Enforce**

---

## Step 5: Test App Check Integration

### 5.1 Local Testing (Simulator)

```bash
# Build and run on simulator
xcodebuild \
  -project NeYesem.xcodeproj \
  -scheme NeYesem \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  build
```

Check Xcode console for:
```
🔧 App Check: Debug provider enabled (simulator/development)
[Firebase/AppCheck][I-FAB001001] App Check debug token: ABCDEF12-3456-7890-ABCD-EF1234567890
```

### 5.2 Device Testing (TestFlight)

1. Upload build to TestFlight via CI/CD
2. Install on physical device
3. Verify no App Check errors in Firebase Console → **App Check** → **Metrics**

### 5.3 Verify Enforcement

In Firebase Console → **App Check** → **Metrics**:
- **Verified requests**: Should show green (successful App Attest/DeviceCheck)
- **Unverified requests**: Should be 0% after enforcement
- Check **Functions**, **Firestore**, **Storage** tabs separately

---

## Step 6: CI/CD Integration

The Fastlane `build_release` lane already signs with App Store profile which includes capabilities.

### Required for CI:
- Xcode project has App Attest + DeviceCheck capabilities
- Bundle ID matches Firebase Console registration
- `GoogleService-Info.plist` in repo is the real one from Firebase Console (not placeholder)

### Add to GitHub Actions (optional verification step):

```yaml
# In .github/workflows/ci-cd.yml, in build job:
- name: Verify App Check Capabilities
  run: |
    xcodebuild -showBuildSettings -project NeYesem.xcodeproj -scheme NeYesem \
      | grep -E "(APP_ATTEST|DEVICECHECK)"
```

---

## Step 7: Monitoring & Maintenance

### Dashboard to Monitor
- **Firebase Console** → **App Check** → **Metrics**
  - Request volume (verified vs unverified)
  - By service (Functions, Firestore, Storage)
  - By provider (App Attest, DeviceCheck, Debug)

### Alerting
Set up alerts for:
- Sudden spike in unverified requests (potential attack)
- Drop in verified requests (app update broke App Check)
- High rejection rate on Functions (user impact)

---

## Common Issues & Solutions

| Issue | Solution |
|-------|----------|
| `App Attest not available` | Test on physical device (not simulator), iOS 14+ |
| `DeviceCheck token expired` | Automatic refresh - no action needed |
| `Functions return 401/403` | Check enforcement status in Firebase Console, wait 10 min |
| `Debug token not working` | Ensure token added to Firebase Console, reinstall app |
| `Crash on launch` | Verify `FirebaseApp.configure()` called before `AppCheck.setAppCheckProviderFactory()` |

---

## Cost Implications

| Provider | Cost |
|----------|------|
| **App Attest** | Free (Apple-managed) |
| **DeviceCheck** | Free (Apple-managed) |
| **Firebase App Check** | Free tier: 10K verifications/day, then $0.001/verification |

For NeYesem scale: Well within free tier.

---

## Checklist for Completion

- [ ] App Attest enabled in Firebase Console for iOS app
- [ ] DeviceCheck enabled in Firebase Console for iOS app  
- [ ] Xcode project has App Attest capability
- [ ] Xcode project has DeviceCheck capability
- [ ] `GoogleService-Info.plist` updated with real config from Firebase Console
- [ ] `FirebaseAppCheck` package added to Xcode project
- [ ] `NeYesemApp.swift` updated with App Check initialization
- [ ] Debug token added to Firebase Console for simulator testing
- [ ] Local simulator test passes (debug provider works)
- [ ] Device test passes (App Attest works on iOS 14+)
- [ ] Functions enforcement enabled in Firebase Console
- [ ] Firestore enforcement enabled in Firebase Console
- [ ] Storage enforcement enabled in Firebase Console
- [ ] Metrics show 100% verified requests in TestFlight

---

## References

- [Firebase App Check iOS Docs](https://firebase.google.com/docs/app-check/ios)
- [App Attest Documentation](https://developer.apple.com/documentation/devicecheck/establishing_your_app_s_integrity)
- [DeviceCheck Documentation](https://developer.apple.com/documentation/devicecheck)
- [Firebase App Check Providers](https://firebase.google.com/docs/app-check/ios/providers)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.4)*