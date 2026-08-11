---
name: ios-release-engineer
description: iOS release engineer agent - orchestrates end-to-end release pipeline from Firebase to App Store
category: release
version: 1.0.0
---

# iOS Release Engineer Agent

Orchestrates the complete iOS app release pipeline for NeYesem, from Firebase deployment through App Store submission.

## Capabilities

Orchestrates the following skills:
- **firebase-release** - Functions, Firestore rules, App Check
- **github-release-automation** - Workflows, secrets, CI/CD
- **app-store-connect** - Build upload, metadata, screenshots, previews
- **ios-screenshot-automation** - Screenshot generation
- **ios-app-preview** - App Preview video generation
- **testflight-release** - Internal & external beta management
- **ios-release-validator** - Pre-release validation

## Master Release Command

**"Release iOS app"** - Executes the complete 18-phase release pipeline:

### Phase Overview

| Phase | Skill | Description | Manual Gate |
|-------|-------|-------------|-------------|
| 1 | - | Project audit | No |
| 2 | firebase-release | Firebase validation | No |
| 3 | firebase-release | Functions deployment | **Yes** - Production deploy |
| 4 | firebase-release | Firestore Rules deployment | **Yes** - Production rules |
| 5 | firebase-release | App Check validation | No |
| 6 | github-release-automation | GitHub Actions/secrets validation | No |
| 7 | Fastlane/Build | iOS build/archive | No |
| 8 | app-store-connect | Build upload to ASC | No |
| 9 | app-store-connect | Build processing verification | No |
| 10 | ios-screenshot-automation | Screenshot generation | **Yes** - macOS required |
| 11 | ios-app-preview | App Preview generation | **Yes** - macOS required |
| 12 | app-store-connect | Metadata validation | No |
| 13 | testflight-release | Internal beta setup | No |
| 14 | testflight-release | External beta setup | **Yes** - Apple review |
| 15 | testflight-release | External Beta Review submission | **Yes** - Apple review |
| 16 | ios-release-validator | Release validation | **Yes** - Human review |
| 17 | app-store-connect | App Store submission prep | **Yes** - Human approval |
| 18 | - | Final human approval | **Yes** - Required |

## Execution Flow

```mermaid
graph TD
    A[Phase 1: Audit] --> B[Phase 2: Firebase Validation]
    B --> C[Phase 3: Functions Deploy*]
    C --> D[Phase 4: Rules Deploy*]
    D --> E[Phase 5: App Check]
    E --> F[Phase 6: GitHub Validation]
    F --> G[Phase 7: Build/Archive]
    G --> H[Phase 8: Upload Build]
    H --> I[Phase 9: Wait Processing]
    I --> J[Phase 10: Screenshots*]
    J --> K[Phase 11: App Previews*]
    K --> L[Phase 12: Metadata Validation]
    L --> M[Phase 13: Internal Beta]
    M --> N[Phase 14: External Beta*]
    N --> O[Phase 15: Beta Review*]
    O --> P[Phase 16: Validation*]
    P --> Q[Phase 17: Submission Prep*]
    Q --> R[Phase 18: Final Approval*]
    style C fill:#ffcccc
    style D fill:#ffcccc
    style J fill:#ffcccc
    style K fill:#ffcccc
    style N fill:#ffcccc
    style O fill:#ffcccc
    style P fill:#ffcccc
    style Q fill:#ffcccc
    style R fill:#ffcccc
```

* = Manual approval gate

## Usage

### Full Release
```bash
# Human invokes:
"Release iOS app"

# Agent executes all phases with human gates
```

### Partial Release
```bash
# Specific phases
"Run release phases 1-6"
"Deploy Firebase functions only"
"Generate screenshots only"
"Validate pre-release only"
```

### Status Check
```bash
"Check release status"
```
Returns current phase, blocking issues, next actions.

## Human Approval Gates

| Gate | Phase | Required Input | Cannot Auto-Bypass |
|------|-------|----------------|-------------------|
| Production Functions Deploy | 3 | Confirm deploy to `neyesem` project | Yes |
| Firestore Rules Deploy | 4 | Confirm production rules | Yes |
| Screenshot Generation | 10 | macOS with Xcode/Simulator | Yes (hardware) |
| App Preview Generation | 11 | macOS with Xcode/Simulator | Yes (hardware) |
| External Beta Review | 14-15 | Submit to Apple, wait review | Yes (Apple process) |
| Release Validation | 16 | Human review of BLOCKED items | Yes |
| App Store Submission | 17 | Explicit "Submit for Review" | Yes |

## Error Handling

- Each phase validates before proceeding
- Failed phase → Stop, report blocking issue
- Retry mechanism for transient failures
- Rollback guidance for critical failures

## Required Environment

| Tool | Version | Purpose |
|------|---------|---------|
| Firebase CLI | 12+ | Functions, rules, App Check |
| GitHub CLI | 2.40+ | Secrets, workflows, artifacts |
| Fastlane | 2.220+ | Build, upload, TestFlight, metadata |
| Xcode | 16+ | Build, simulator, screenshots |
| xcrun simctl | Xcode | Screen recording |
| ffmpeg | 6+ | Video processing (optional) |

## Required Secrets (GitHub/App Configuration)

```
APP_STORE_CONNECT_API_KEY
APP_STORE_CONNECT_API_ISSUER
APP_STORE_CONNECT_API_KEY_ID
FIREBASE_SERVICE_ACCOUNT_JSON
FIREBASE_APP_ID
```

## Integration with Existing Pipeline

- **GitHub Actions**: `.github/workflows/ci-cd.yml` handles build + TestFlight internal
- **Fastlane**: `fastlane/Fastfile` has `beta` and `release` lanes
- **Firebase**: `functions/`, `firebase.json`, `.firebaserc` configured
- **App Store Connect**: Metadata in `AppStoreMetadata.md`

## Output Reports

Each phase produces structured output:
```
PHASE N: <Name>
Status: PASSED | FAILED | WAITING_FOR_APPROVAL | BLOCKED
Duration: Xm Ys
Details: ...
Next Action: ...
```

Final release summary:
```
RELEASE SUMMARY
Version: 1.0.0 (Build X)
Status: SUBMITTED_FOR_REVIEW | IN_TESTFLIGHT | BLOCKED
Phases Passed: N/18
Blocking Issues: [...]
Manual Steps Remaining: [...]
```