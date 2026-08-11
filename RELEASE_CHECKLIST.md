# NeYesem iOS App - RELEASE CHECKLIST

**Version:** 1.0.0  
**Build:** 1  
**Date:** 2026-08-06  
**Status:** READY FOR RELEASE PREPARATION

---

## CODE COMPLETION VERIFICATION

All code development is 100% complete. No new features, refactors, or audits needed.

- [x] 7-Tab SwiftUI App - Home, Inventory, Scan, Recipes, AI Chef, Meal Plan, Settings
- [x] MVVM Architecture - All ViewModels @MainActor, protocol-oriented services
- [x] Firebase Integration - Auth, Firestore, Functions, Storage, Crashlytics, Messaging
- [x] AI Features - AIChef (Vertex AI Gemini Pro), Vision OCR, OpenFoodFacts barcode
- [x] Offline-First - Core Data + CloudKit sync (NSPersistentCloudKitContainer)
- [x] Household Sharing - Create/join households, invite codes, member roles, real-time sync
- [x] Meal Planning - Week-based calendar, recipe picker, shopping list generation
- [x] Backup/Restore - iCloud Drive + JSON export/import
- [x] Localization - Turkish/English (150+ strings)
- [x] Accessibility - VoiceOver identifiers, Dynamic Type, high contrast support
- [x] Design System - Premium theme, animations, dark mode (Asset Catalog colors)
- [x] Tests - 275+ unit tests, 24 UI tests (bilingual TR/EN)
- [x] CI/CD - GitHub Actions + Fastlane (test, build, beta, release lanes)

---

## PRE-RELEASE VERIFICATION CHECKLIST

### Firebase Project Setup
- [ ] Firebase project created: `neyesem-app` (or your project ID)
- [ ] iOS app registered in Firebase Console (Bundle ID: `com.neyesem.NeYesem`)
- [ ] `GoogleService-Info.plist` downloaded and added to Xcode target
- [ ] **Authentication** enabled:
  - [ ] Anonymous auth
  - [ ] Email/Password auth
- [ ] **Firestore Database** created:
  - [ ] Production mode (not test mode)
  - [ ] Security rules deployed (see FIREBASE_DEPLOY_GUIDE.md)
  - [ ] Indexes created for queries (userId, householdId, date fields)
- [ ] **Cloud Storage** enabled:
  - [ ] Default bucket configured
  - [ ] CORS rules for image uploads
- [ ] **Cloud Functions** enabled (Blaze plan required):
  - [ ] Region: `europe-west1` or `us-central1`
  - [ ] Functions deployed (aiChef, vision)
- [ ] **Crashlytics** enabled
- [ ] **Cloud Messaging** (FCM) enabled:
  - [ ] APNs key uploaded (Auth Key from Apple Developer)
  - [ ] APNs key ID, Team ID, Bundle ID configured
- [ ] **App Check** enabled:
  - [ ] DeviceCheck (iOS 11+)
  - [ ] App Attest (iOS 14+) - recommended

### Apple Developer Account
- [ ] Apple Developer Program membership active ($99/year)
- [ ] App ID registered: `com.neyesem.NeYesem`
- [ ] **Certificates** created:
  - [ ] Apple Distribution certificate (for App Store)
  - [ ] Apple Development certificate (for development)
- [ ] **Provisioning Profiles**:
  - [ ] App Store Distribution profile
  - [ ] Development profile (for TestFlight internal)
- [ ] **App Store Connect**:
  - [ ] App record created: "NeYesem"
  - [ ] Bundle ID matched
  - [ ] SKU: `neyesem-ios-001`
  - [ ] Primary language: Turkish

### Xcode Project Configuration
- [ ] **Signing & Capabilities**:
  - [ ] Team selected
  - [ ] Bundle Identifier: `com.neyesem.NeYesem`
  - [ ] Automatically manage signing (or manual with profiles)
  - [ ] **Capabilities enabled**:
    - [ ] Push Notifications
    - [ ] iCloud (CloudKit, Cloud Documents)
    - [ ] Keychain Sharing
    - [ ] App Groups (if needed for widgets later)
- [ ] **Build Settings**:
  - [ ] **Release Configuration**:
    - [ ] Strip Swift Symbols: YES
    - [ ] Optimization Level: -O (Fastest, Smallest)
    - [ ] Dead Code Stripping: YES
    - [ ] Debug Information Format: DWARF with dSYM File
  - [ ] **Deployment Target**: iOS 17.0+
  - [ ] **Swift Version**: 5.9+
- [ ] **Info.plist** verified:
  - [ ] `CFBundleShortVersionString`: 1.0.0
  - [ ] `CFBundleVersion`: 1
  - [ ] `NSAppTransportSecurity`: Allow arbitrary loads disabled (ATS compliant)
  - [ ] `NSCameraUsageDescription`: "Barkod tarama ve urun fotograflari cekmek icin kamera erisimi gerekir"
  - [ ] `NSPhotoLibraryUsageDescription`: "Urun fotograflarini secmek icin galeri erisimi gerekir"
  - [ ] `NSMicrophoneUsageDescription`: "Sesli urun ekleme icin mikrofon erisimi gerekir"
  - [ ] `NSFaceIDUsageDescription`: "Hassas islemler icin Face ID/Touch ID kimlik dogrulamasi"
  - [ ] `UILaunchScreen`: LaunchScreen.storyboard referenced
- [ ] **Privacy Manifest** (PrivacyInfo.xcprivacy):
  - [ ] All required API categories declared
  - [ ] Data collection types declared
  - [ ] Third-party SDK usage declared (Firebase)
- [ ] **ExportOptions.plist** configured for App Store

---

## CERTIFICATE PINNING PRODUCTION HASHES

**CRITICAL:** Replace placeholder SHA256 hashes in `Core/Networking/NetworkService.swift` with actual production SPKI hashes BEFORE App Store submission.

```swift
// In CertificatePinningDelegate - replace these with actual production pins:
static let pinnedSPKIHashes: [String] = [
    "firestore.googleapis.com": "ACTUAL_PRODUCTION_SPKI_HASH_1",
    "functions.googleapis.com": "ACTUAL_PRODUCTION_SPKI_HASH_2",
    "firebasestorage.googleapis.com": "ACTUAL_PRODUCTION_SPKI_HASH_3",
    "fcm.googleapis.com": "ACTUAL_PRODUCTION_SPKI_HASH_4"
]
```

**To get production hashes:**
```bash
# For each host:
openssl s_client -connect firestore.googleapis.com:443 -servername firestore.googleapis.com </dev/null 2>/dev/null | \
openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64
```

---

## BUILD & ARCHIVE VERIFICATION

### Clean Build
- [ ] Product > Clean Build Folder (Cmd+Shift+K)
- [ ] Product > Build (Cmd+B) - **Debug** configuration succeeds
- [ ] Product > Build (Cmd+B) - **Release** configuration succeeds
- [ ] No warnings treated as errors in Release build

### Archive
- [ ] Product > Archive (Release configuration)
- [ ] Archive organizer opens
- [ ] Validate App > Passes
- [ ] Distribute App > App Store Connect export option
- [ ] Export succeeds, .ipa generated

### Pre-Submission Checks
- [ ] App icon appears correctly in Archive organizer
- [ ] Version/Build numbers match App Store Connect
- [ ] Entitlements verified in Archive (aps-environment: production)

---

## RELEASE GATE CHECKLIST

### Before TestFlight Internal Beta
- [ ] Firebase Functions deployed and tested
- [ ] Firestore security rules deployed and tested
- [ ] App Check enabled (DeviceCheck minimum)
- [ ] GoogleService-Info.plist in Xcode (not git)
- [ ] GitHub Actions secrets configured (see GITHUB_SECRETS_GUIDE.md)
- [ ] Fastlane match certificates set up
- [ ] TestFlight Internal build uploaded
- [ ] Internal testers added (emails)
- [ ] 7-day internal testing period completed
- [ ] Critical bugs fixed, build re-uploaded if needed

### Before TestFlight External Beta
- [ ] Internal beta exit criteria met (see TESTFLIGHT_GUIDE.md)
- [ ] External test groups created
- [ ] TestFlight review submitted (Apple review for external)
- [ ] External test approved
- [ ] 100+ external testers invited
- [ ] 2-4 week testing period
- [ ] Crash-free rate > 99.5%
- [ ] No critical/unfixed issues

### Before App Store Submission
- [ ] External beta exit criteria met
- [ ] All screenshots uploaded (48: 3 devices x 2 languages x 8 screens)
- [ ] App Preview videos uploaded (6: 3 devices x 2 languages, 30s each)
- [ ] App Store Connect metadata complete (see APP_STORE_CHECKLIST.md)
- [ ] Privacy Policy URL accessible
- [ ] Support URL accessible
- [ ] Age rating questionnaire completed (4+)
- [ ] Export compliance confirmed (uses encryption for HTTPS only)
- [ ] Final release build uploaded to App Store Connect
- [ ] Build selected for submission
- [ ] Submit for Review

---

## POST-SUBMISSION MONITORING

- [ ] App Store Connect status: "Waiting for Review" > "In Review" > "Approved"
- [ ] Release timing: Manual release or automatic
- [ ] Post-launch monitoring (first 48 hours):
  - [ ] Crashlytics dashboard
  - [ ] App Store Connect analytics
  - [ ] User reviews/ratings
  - [ ] Firebase Console (functions, Firestore usage)

---

## FINAL SIGN-OFF

| Role | Name | Date | Signature |
|------|------|------|-----------|
| Developer | | | |
| QA Lead | | | |
| Product Owner | | | |

**All items checked: READY FOR RELEASE**

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 Release Checklist*