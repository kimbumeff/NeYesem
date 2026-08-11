---
name: ios-release-validator
description: Pre-release validation checklist for iOS app deployment
category: release
version: 1.0.0
---

# iOS Release Validator Skill

Automated pre-release validation to ensure all requirements are met before deployment.

## Capabilities

- **Technical Validation**: Build, signing, provisioning, configuration
- **App Store Validation**: Metadata, screenshots, app previews, version
- **TestFlight Validation**: Groups, builds, beta review status
- **GitHub Validation**: Workflows, secrets, CI/CD status
- **Firebase Validation**: Functions, rules, App Check, config

## Validation Categories

### TECHNICAL

| Check | Command/Method | Pass Criteria |
|-------|----------------|---------------|
| Xcode Build | `xcodebuild -scheme NeYesem -configuration Release` | Build succeeds, no errors |
| Code Signing | `codesign -dv --verbose=4 build/NeYesem.app` | Valid distribution cert |
| Provisioning Profile | `security cms -D -i profile.mobileprovision` | App Store profile, valid |
| Bundle Identifier | `Info.plist` CFBundleIdentifier | `com.neyesem.neyesem` |
| Version Number | `Info.plist` CFBundleShortVersionString | Matches App Store Connect version |
| Build Number | `Info.plist` CFBundleVersion | Incremented, unique |
| Firebase Config | `GoogleService-Info.plist` exists | Valid project ID, bundle ID |
| Firebase Functions | `firebase functions:list` | generateRecipe, processImage deployed |
| Firestore Rules | `firebase firestore:rules:get` | Rules deployed, valid syntax |
| App Check | `firebase appcheck:list` | DeviceCheck + App Attest enabled |
| Production Config | `Release.xcconfig` / build settings | No debug flags, optimized |

### APP STORE

| Check | Method | Pass Criteria |
|-------|--------|---------------|
| App Exists | App Store Connect API | App record exists |
| Bundle ID Match | API / App Store Connect | Matches `com.neyesem.neyesem` |
| Version Created | API / App Store Connect | Version 1.0.0 exists |
| Build Uploaded | API / builds list | Build uploaded, status `VALID` |
| Build Processed | API / build details | Processing complete |
| Screenshots | API / App Store Connect | 48+ screenshots (3 devices x 2 langs x 8) |
| App Previews | API / App Store Connect | 6+ videos (3 devices x 2 langs) |
| Metadata (TR) | API / version localization | Description, keywords, whats new |
| Metadata (EN) | API / version localization | Description, keywords, whats new |
| Privacy Info | API / version | Privacy policy URL, data types |
| Export Compliance | API / version | Encryption declaration |
| Review Info | API / version | Contact, demo account if needed |
| Age Rating | API / version | 4+ set |

### TESTFLIGHT

| Check | Method | Pass Criteria |
|-------|--------|---------------|
| Internal Group | API / betaGroups | "Internal Testers" exists |
| Build Assigned (Internal) | API / betaGroups/builds | Build assigned to internal |
| External Group | API / betaGroups | "External Beta Testers" exists |
| Beta Review Status | API / betaAppReviewDetail | Status tracked |
| External Testing | Beta review approved | `EXTERNAL_APPROVED` |

### GITHUB

| Check | Method | Pass Criteria |
|-------|--------|---------------|
| Workflow Exists | `gh workflow list` | `ci-cd.yml` present |
| Secrets Present | `gh secret list` | All 5 required secrets |
| Recent Run Success | `gh run list` | Latest main build passed |

## Execution

### Full Validation
```bash
# Run all checks
ios-release-validator validate --all
```

### Category Specific
```bash
ios-release-validator validate --technical
ios-release-validator validate --appstore
ios-release-validator validate --testflight
ios-release-validator validate --github
ios-release-validator validate --firebase
```

### CI/CD Integration
```yaml
# GitHub Actions step
- name: Pre-release validation
  run: |
    # Check build
    # Check secrets
    # Check Firebase
    # Output: READY_FOR_RELEASE or BLOCKED
```

## Output

### READY_FOR_RELEASE
```
VALIDATION PASSED
Status: READY_FOR_RELEASE
All checks passed. Proceed with deployment.
```

### BLOCKED
```
VALIDATION FAILED
Status: BLOCKED
Blocking Issues:
- TECHNICAL: Build failed - codesign error
- APP_STORE: Screenshots missing - only 32/48 uploaded
- TESTFLIGHT: Beta review rejected - needs privacy policy update
- GITHUB: Missing secret FIREBASE_SERVICE_ACCOUNT_JSON
- FIREBASE: Functions not deployed - generateRecipe missing
```

## Integration

- **Release Agent**: Called at PHASE 16 (Release Validation)
- **GitHub Actions**: Can be a pre-deploy check job
- **Fastlane**: Can be a before_deploy hook
- **Local**: Run manually before release

## Manual Approval Gates

- **Final human review** of validation report before proceeding
- **Cannot auto-override** BLOCKED status
