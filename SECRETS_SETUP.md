// Importers/Callers: None (documentation file)
// Affected API: GitHub Actions CI/CD Pipeline
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# GitHub Actions Secrets Configuration Guide

This document provides step-by-step instructions for configuring the 4 required GitHub repository secrets for the NeYesem CI/CD pipeline.

## Required Secrets

| Secret Name | Description | Required For |
|-------------|-------------|--------------|
| `APP_STORE_CONNECT_API_KEY` | Base64-encoded .p8 private key from App Store Connect | TestFlight & App Store deployment |
| `APP_STORE_CONNECT_API_ISSUER` | Issuer ID from App Store Connect (UUID) | TestFlight & App Store deployment |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID from App Store Connect (e.g., `ABC123DEFG`) | TestFlight & App Store deployment |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Firebase service account JSON for CI/CD | Firebase Functions deploy, Crashlytics dSYM upload |

---

## 1. App Store Connect API Key Setup

### Step 1: Generate API Key in App Store Connect

1. Go to [App Store Connect](https://appstoreconnect.apple.com)
2. Navigate to **Users and Access** → **Integrations** (sidebar)
3. Click **+** to create a new key
4. Name: `NeYesem-CI-CD` (or descriptive name)
5. Access: **App Manager** (minimum for TestFlight/App Store deployment)
6. Click **Generate**
7. **IMPORTANT**: Download the `.p8` file immediately - you cannot download it again!

### Step 2: Note the Key Details

From the generated key, record:
- **Key ID** (e.g., `ABC123DEFG`) → This is `APP_STORE_CONNECT_API_KEY_ID`
- **Issuer ID** (e.g., `12345678-abcd-efgh-ijkl-123456789012`) → This is `APP_STORE_CONNECT_API_ISSUER`

### Step 3: Encode Private Key as Base64

```bash
# On macOS/Linux:
base64 -i AuthKey_ABC123DEFG.p8 | tr -d '\n'

# On Windows PowerShell:
[Convert]::ToBase64String([IO.File]::ReadAllBytes("AuthKey_ABC123DEFG.p8")) -replace "`n",""
```

Copy the output → This is `APP_STORE_CONNECT_API_KEY` (single line, no newlines)

---

## 2. Firebase Service Account Setup

### Step 1: Create Service Account in Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select project: `neyesem`
3. Go to **Project Settings** (gear icon) → **Service accounts**
4. Click **Generate new private key**
5. Save the downloaded JSON file securely

### Step 2: Prepare for GitHub Secret

The JSON needs to be a single-line string. Options:

**Option A: Using jq (recommended)**
```bash
jq -c . serviceAccount.json | pbcopy  # macOS
jq -c . serviceAccount.json | clip    # Windows
```

**Option B: Using Python**
```bash
python -c "import json, sys; print(json.dumps(json.load(open('serviceAccount.json'))))" | pbcopy
```

**Option C: Manual** - Copy the JSON content and remove all whitespace/newlines manually.

The result → This is `FIREBASE_SERVICE_ACCOUNT_JSON`

---

## 3. Add Secrets to GitHub Repository

### Via GitHub Web UI

1. Go to your GitHub repository: `https://github.com/<owner>/<repo>`
2. Click **Settings** tab
3. In left sidebar: **Secrets and variables** → **Actions**
4. Click **New repository secret** (repeat for each secret)

| Name | Value |
|------|-------|
| `APP_STORE_CONNECT_API_KEY` | Paste the Base64-encoded .p8 key |
| `APP_STORE_CONNECT_API_ISSUER` | Paste the Issuer ID (UUID) |
| `APP_STORE_CONNECT_API_KEY_ID` | Paste the Key ID (e.g., `ABC123DEFG`) |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Paste the minified JSON |

### Via GitHub CLI (if authenticated)

```bash
gh secret set APP_STORE_CONNECT_API_KEY --body "$(base64 -i AuthKey_ABC123DEFG.p8 | tr -d '\n')"
gh secret set APP_STORE_CONNECT_API_ISSUER --body "12345678-abcd-efgh-ijkl-123456789012"
gh secret set APP_STORE_CONNECT_API_KEY_ID --body "ABC123DEFG"
gh secret set FIREBASE_SERVICE_ACCOUNT_JSON --body "$(jq -c . serviceAccount.json)"
```

---

## 4. Verify Secrets Work

### Test CI/CD Pipeline

1. Push to `main` branch or create a PR
2. Go to **Actions** tab in GitHub
3. Watch the workflow run:
   - ✅ `lint` - SwiftLint passes
   - ✅ `test` - Unit tests pass (85 tests)
   - ✅ `build` - Archive & IPA export succeeds
   - ✅ `deploy-testflight` - Upload to TestFlight (on main branch push)

### Common Issues

| Issue | Solution |
|-------|----------|
| `Invalid API Key` | Verify Base64 encoding - must be single line, no newlines |
| `Issuer ID not found` | Check Issuer ID matches App Store Connect exactly |
| `Firebase permission denied` | Ensure service account has `Firebase Admin` role in GCP IAM |
| `Fastlane upload fails` | Verify App Store Connect API key has **App Manager** role |

---

## 5. Security Best Practices

- ✅ **Never commit secrets** to the repository (`.gitignore` includes `*.p8`, `serviceAccount.json`)
- ✅ **Rotate keys periodically** (every 90 days recommended)
- ✅ **Use minimal permissions** - App Manager role only, not Admin
- ✅ **Limit service account** - Create dedicated CI/CD service account in Firebase/GCP
- ✅ **Monitor usage** - Check GitHub Actions logs for unauthorized access attempts

---

## 6. Required Roles Summary

### App Store Connect API Key
- **Role**: App Manager
- **Permission**: Apps → Manage TestFlight builds, App Store submissions

### Firebase Service Account
- **GCP IAM Role**: Firebase Admin SDK Administrator Service Agent (`roles/firebase.adminSdkAdminServiceAgent`)
- **Or Custom**: 
  - `firebase.projects.get`
  - `firebase.projects.update`
  - `cloudfunctions.functions.*` (for Functions deploy)
  - `crashlytics.symbols.upload` (for dSYM upload)

---

## 7. Troubleshooting Checklist

If deployment fails:

- [ ] All 4 secrets added to GitHub repository (not environment)
- [ ] Secrets spelled exactly as in `.github/workflows/ci-cd.yml` (case-sensitive)
- [ ] `APP_STORE_CONNECT_API_KEY` is single-line Base64 (no `\n`)
- [ ] `FIREBASE_SERVICE_ACCOUNT_JSON` is valid minified JSON
- [ ] App Store Connect API key not expired (keys don't expire but can be revoked)
- [ ] Firebase project ID in service account matches `neyesem`
- [ ] Fastlane `Appfile` has correct `app_identifier` (`com.neyesem.app` or your bundle ID)

---

## 8. References

- [App Store Connect API Docs](https://developer.apple.com/documentation/appstoreconnectapi)
- [Fastlane App Store Connect API](https://docs.fastlane.tools/app-store-connect-api/)
- [Firebase Admin SDK Setup](https://firebase.google.com/docs/admin/setup)
- [GitHub Actions Secrets](https://docs.github.com/en/actions/security-guides/encrypted-secrets)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.2)*