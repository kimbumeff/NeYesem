// Importers/Callers: None (documentation file)
// Affected API: Fastlane upload_symbols lane, Firebase Crashlytics
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# Crashlytics dSYM Upload Test Guide

This document provides step-by-step instructions for testing the Fastlane `upload_symbols` lane to ensure dSYM files are correctly uploaded to Firebase Crashlytics.

## Prerequisites

- Xcode project built for Release configuration
- Firebase project configured in [Firebase Console](https://console.firebase.google.com)
- `FIREBASE_SERVICE_ACCOUNT_JSON` secret configured in GitHub (see `SECRETS_SETUP.md`)
- `FIREBASE_APP_ID` available from Firebase Console

## Test Steps

### Option 1: Local Test (requires macOS + Xcode)

```bash
# 1. Navigate to fastlane directory
cd fastlane

# 2. Install dependencies
bundle install

# 3. Build release archive (generates dSYM)
cd ..
xcodebuild \
  -project NeYesem.xcodeproj \
  -scheme NeYesem \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath ./build/NeYesem.xcarchive \
  archive \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO

# 4. Export IPA (includes dSYM in archive)
xcodebuild \
  -exportArchive \
  -archivePath ./build/NeYesem.xcarchive \
  -exportPath ./build/export \
  -exportOptionsPlist ExportOptions.plist

# 5. Run upload_symbols lane (needs FIREBASE_SERVICE_ACCOUNT_JSON and FIREBASE_APP_ID env vars)
export FIREBASE_SERVICE_ACCOUNT_JSON='<your-minified-service-account-json>'
export FIREBASE_APP_ID='1:123456789:ios:abcdef123456'  # From Firebase Console > Project Settings > General

bundle exec fastlane upload_symbols
```

### Option 2: GitHub Actions Test (Recommended)

1. Push a commit to `main` branch with version bump
2. The `build` job will create the archive with dSYM
3. Manually trigger a workflow dispatch to test `upload_symbols`:

```yaml
# Add to .github/workflows/ci-cd.yml (temporary test step)
# Under deploy-testflight job, after upload_artifact:
- name: Test Crashlytics dSYM Upload
  if: github.ref == 'refs/heads/main' && github.event_name == 'push'
  env:
    FIREBASE_SERVICE_ACCOUNT_JSON: ${{ secrets.FIREBASE_SERVICE_ACCOUNT_JSON }}
    FIREBASE_APP_ID: ${{ secrets.FIREBASE_APP_ID }}
  run: |
    cd fastlane
    bundle exec fastlane upload_symbols
```

### Option 3: Add to CI/CD Pipeline Permanently

Update `.github/workflows/ci-cd.yml` to include dSYM upload in the build job:

```yaml
# In the build job, after "Export IPA" step:
- name: Upload dSYM to Crashlytics
  if: github.ref == 'refs/heads/main'
  env:
    FIREBASE_SERVICE_ACCOUNT_JSON: ${{ secrets.FIREBASE_SERVICE_ACCOUNT_JSON }}
    FIREBASE_APP_ID: ${{ secrets.FIREBASE_APP_ID }}
  run: |
    cd fastlane
    bundle exec fastlane upload_symbols
```

## Verify Upload Success

### In Firebase Console:

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select project: `neyesem`
3. Navigate to **Crashlytics** → **dSYMs** tab
4. Verify the uploaded dSYM appears:
   - Status: **Processed** (green checkmark)
   - UUID matches the build's dSYM UUID
   - Timestamp is recent

### Verify dSYM UUID Matches Build:

```bash
# Get UUID from archive
dwarfdump --uuid ./build/NeYesem.xcarchive/dSYMs/NeYesem.app.dSYM/Contents/Resources/DWARF/NeYesem

# Should match what's shown in Firebase Console
```

## Common Issues & Solutions

| Issue | Solution |
|-------|----------|
| `GoogleService-Info.plist not found` | Ensure `download_google_service_info_plist` step runs with correct `FIREBASE_APP_ID` |
| `Authentication failed` | Verify `FIREBASE_SERVICE_ACCOUNT_JSON` is valid and service account has `Firebase Admin` role |
| `upload-symbols binary not found` | Ensure `FirebaseCrashlytics` pod is installed - run `pod install` in project root |
| `dSYM not found in archive` | Build with `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` (Release default) |
| `Bundle ID mismatch` | Ensure `GoogleService-Info.plist` BUNDLE_ID matches Xcode project bundle ID |

## Required Environment Variables

| Variable | Source | Example |
|----------|--------|---------|
| `FIREBASE_SERVICE_ACCOUNT_JSON` | GitHub Secret | Minified JSON from Firebase Console |
| `FIREBASE_APP_ID` | Firebase Console > Project Settings > General | `1:123456789:ios:abcdef123456` |

## Add FIREBASE_APP_ID to GitHub Secrets

1. Go to [Firebase Console](https://console.firebase.google.com) → Project `neyesem`
2. **Project Settings** (gear) → **General** tab
3. Under **Your apps**, click iOS app
4. Copy **App ID** (format: `1:123456789:ios:abcdef123456`)
5. Add to GitHub: Settings → Secrets → Actions → New secret:
   - Name: `FIREBASE_APP_ID`
   - Value: Paste the App ID

## Fastlane Lane Reference

```ruby
# fastlane/Fastfile
desc "Upload symbols to Firebase Crashlytics"
lane :upload_symbols do
  download_google_service_info_plist(
    bundle_id: "com.neyesem.neyesem",
    app_id: ENV["FIREBASE_APP_ID"],
    json_secret: ENV["FIREBASE_SERVICE_ACCOUNT_JSON"]
  )
  upload_symbols_to_crashlytics(
    gsp_path: "./GoogleService-Info.plist",
    binary_path: "./Pods/FirebaseCrashlytics/upload-symbols"
  )
end
```

## Checklist for Completion

- [ ] `FIREBASE_APP_ID` secret added to GitHub
- [ ] Local test: `bundle exec fastlane upload_symbols` runs without error
- [ ] Firebase Console shows dSYM as "Processed"
- [ ] dSYM UUID matches built archive
- [ ] CI/CD pipeline includes dSYM upload step
- [ ] Test crash in TestFlight build appears symbolicated in Crashlytics

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.3)*