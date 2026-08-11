---
name: firebase-release
description: Firebase deployment and configuration management for iOS release
category: deployment
version: 1.0.0
---

# Firebase Release Skill

Manages Firebase deployment operations for the NeYesem iOS app release pipeline.

## Capabilities

- **Functions Deployment**: Deploy Cloud Functions (aiChef, processImage)
- **Firestore Rules Deployment**: Deploy security rules
- **App Check Validation**: Verify App Check configuration
- **Project Validation**: Verify Firebase project configuration
- **Environment Validation**: Check production environment setup

## Prerequisites

- Firebase CLI installed (`npm install -g firebase-tools`)
- Authenticated with Firebase (`firebase login`)
- Project configured (`.firebaserc` with default project)
- Functions built (`cd functions && npm run build`)

## Commands

### Deploy Functions
```bash
cd functions && firebase deploy --only functions
```
Validates:
- Functions build successful
- All functions deployed (generateRecipe, processImage)
- No deployment errors

### Deploy Firestore Rules
```bash
firebase deploy --only firestore:rules
```
Requires: `firestore.rules` file in project root

### Validate App Check
```bash
firebase appcheck:list --project=neyesem
```
Verifies:
- App Check enabled
- DeviceCheck provider configured
- App Attest provider configured (iOS 14+)

### Validate Project Configuration
```bash
firebase projects:list
firebase use neyesem
firebase functions:list
```

## Configuration Files

- `.firebaserc` - Project alias configuration
- `firebase.json` - Firebase hosting/functions configuration
- `functions/package.json` - Functions dependencies and scripts
- `firestore.rules` - Firestore security rules (to be created)

## Error Handling

| Error | Resolution |
|-------|------------|
| "Project not found" | Run `firebase use neyesem` or check `.firebaserc` |
| "Functions build failed" | Run `cd functions && npm run build` locally first |
| "Permission denied" | Re-authenticate with `firebase login --reauth` |
| "Rules deploy failed" | Validate rules syntax with `firebase firestore:rules:test` |

## Integration Points

- **GitHub Actions**: Used in `deploy-testflight` and `deploy-release` jobs
- **Fastlane**: `upload_symbols` lane uses Firebase service account
- **App Store Connect**: Functions must be deployed before TestFlight testing

## Manual Approval Gates

- Production Functions deployment requires confirmation
- Firestore rules changes in production require review
- App Check configuration changes require Firebase Console access