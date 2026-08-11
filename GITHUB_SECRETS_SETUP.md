// Importers/Callers: .github/workflows/ci-cd.yml (references these secrets), fastlane/Fastfile (uses env vars)
// Affected API: GitHub Actions Secrets, App Store Connect API, Firebase Admin SDK
// Data Schemas: None (documentation only)
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

# GitHub Actions Secrets Setup Guide

This document explains how to configure the required GitHub repository secrets for the NeYesem CI/CD pipeline.

## Required Secrets

### 1. App Store Connect API (TestFlight & App Store Deployment)

These three secrets are **required** for deploying to TestFlight and App Store:

| Secret Name | Description | How to Obtain |
|-------------|-------------|---------------|
| `APP_STORE_CONNECT_API_KEY` | Base64-encoded private key (.p8 file) | App Store Connect → Users and Access → Keys → Generate API Key → Download .p8 file → `base64 -i AuthKey_XXXXXX.p8` |
| `APP_STORE_CONNECT_API_ISSUER` | App Store Connect API Issuer ID | App Store Connect → Users and Access → Keys → API Key Details → Issuer ID |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API Key ID | App Store Connect → Users and Access → Keys → API Key Details → Key ID |

**Steps to generate App Store Connect API Key:**
1. Log in to [App Store Connect](https://appstoreconnect.apple.com)
2. Go to **Users and Access** → **Keys** tab
3. Click **+** to generate a new API Key
4. Name: "GitHub Actions CI/CD"
5. Role: **App Manager** (minimum for TestFlight) or **Admin** (for App Store submission)
6. Download the `.p8` file (you can only download once!)
7. Note the **Key ID** and **Issuer ID** from the key details page
8. Encode the private key to Base64:
   ```bash
   base64 -i AuthKey_XXXXXX.p8 | pbcopy
   ```

### 2. Firebase (Crashlytics Symbol Upload)

| Secret Name | Description | How to Obtain |
|-------------|-------------|---------------|
| `FIREBASE_APP_ID` | Firebase App ID | Firebase Console → Project Settings → General → Your Apps → iOS App ID |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Base64-encoded Firebase Service Account JSON | Firebase Console → Project Settings → Service Accounts → Generate New Private Key → Download JSON → `base64 -i service-account.json` |

**Steps for Firebase Service Account:**
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project → **Project Settings** (gear icon) → **Service Accounts** tab
3. Click **Generate New Private Key** → Download the JSON file
4. Encode to Base64:
   ```bash
   base64 -i firebase-service-account.json | pbcopy
   ```

## How to Add Secrets to GitHub

1. Go to your GitHub repository: `https://github.com/<username>/<repo-name>`
2. Click **Settings** tab (top right)
3. In left sidebar, go to **Secrets and variables** → **Actions**
4. Click **New repository secret** for each secret above
5. Enter the exact **Name** (case-sensitive) and **Secret** value
6. Click **Add secret**

## Verification

After adding all secrets, trigger a workflow to verify:
- Push to `main` branch → Should run lint, test, build, and deploy to TestFlight
- Create a GitHub Release → Should run lint, test, build, and deploy to App Store

## Important Notes

- **Never commit secrets** to the repository
- **Rotate keys periodically** (Apple allows up to 50 API keys)
- The `.p8` private key can only be downloaded **once** — save it securely
- Service Account JSON should have **Editor** role minimum for Crashlytics uploads
- TestFlight deployment only runs on pushes to `main` branch
- App Store deployment runs on GitHub Releases or manual workflow dispatch

## Troubleshooting

| Error | Solution |
|-------|----------|
| "Invalid API Key" | Verify Key ID, Issuer ID, and Base64 key are correct |
| "Permission denied" | Ensure API Key has App Manager/Admin role in App Store Connect |
| "Firebase upload failed" | Verify FIREBASE_APP_ID matches bundle ID and Service Account has Editor role |
| "Code signing failed" | Check `sync_code_signing` in Fastfile matches your certificate setup |

## Quick Reference: Secret Names

```
APP_STORE_CONNECT_API_KEY
APP_STORE_CONNECT_API_ISSUER
APP_STORE_CONNECT_API_KEY_ID
FIREBASE_APP_ID
FIREBASE_SERVICE_ACCOUNT_JSON
```