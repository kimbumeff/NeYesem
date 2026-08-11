# NeYesem iOS App - GITHUB SECRETS GUIDE

**Version:** 1.0.0  
**Date:** 2026-08-06  
**Repository:** github.com/yourusername/NeYesem

---

## REQUIRED GITHUB ACTIONS SECRETS

Go to: **Repository Settings > Secrets and variables > Actions > New repository secret**

### 1. APP_STORE_CONNECT_API_KEY
**Description:** Base64-encoded .p8 private key for App Store Connect API
**How to get:**
1. App Store Connect > Users & Access > Integrations > App Store Connect API
2. Generate new key or use existing (App Manager or Admin role)
3. Download .p8 file (save securely!)
4. Encode to base64:
```bash
base64 -i AuthKey_XXXXXXXXX.p8 | pbcopy
```
**Value:** Paste base64 string

### 2. APP_STORE_CONNECT_API_KEY_ID
**Description:** Key ID from App Store Connect API
**Format:** `XXXXXXXXX` (10-character alphanumeric)
**Value:** Key ID from step 1

### 3. APP_STORE_CONNECT_API_ISSUER
**Description:** Issuer ID from App Store Connect API
**Format:** UUID (e.g., `12345678-abcd-1234-abcd-1234567890ab`)
**Value:** Issuer ID from step 1

### 4. FIREBASE_SERVICE_ACCOUNT_JSON
**Description:** Firebase service account for CI/CD deployments
**How to get:**
1. Firebase Console > Project Settings > Service Accounts
2. Generate new private key
3. Save JSON file securely
4. Encode to base64:
```bash
base64 -i firebase-service-account.json | pbcopy
```
**Value:** Paste base64 string

### 5. FIREBASE_APP_ID (Optional - Crashlytics dSYM)
**Description:** Firebase App ID for iOS app
**Where to find:** Firebase Console > Project Settings > General > iOS App
**Format:** `1:1234567890:ios:abcdef123456`
**Value:** App ID

### 6. MATCH_PASSWORD (Optional - Fastlane match)
**Description:** Passphrase for Fastlane match certificate repo
**Value:** Your match repository passphrase

---

## OPTIONAL SECRETS

### SLACK_WEBHOOK_URL
**Description:** Slack webhook for CI/CD notifications
**How to get:** Slack App > Incoming Webhooks > Add to Workspace
**Value:** Webhook URL

### TELEGRAM_BOT_TOKEN / TELEGRAM_CHAT_ID
**Description:** Telegram notifications
**Value:** Bot token and chat ID

---

## VERIFICATION

### Test Secrets in Workflow
```yaml
name: Verify Secrets
on: workflow_dispatch
jobs:
  verify:
    runs-on: macos-latest
    steps:
      - run: |
          echo "API Key: ${{ secrets.APP_STORE_CONNECT_API_KEY != '' && 'SET' || 'MISSING' }}"
          echo "Key ID: ${{ secrets.APP_STORE_CONNECT_API_KEY_ID != '' && 'SET' || 'MISSING' }}"
          echo "Issuer: ${{ secrets.APP_STORE_CONNECT_API_ISSUER != '' && 'SET' || 'MISSING' }}"
          echo "Firebase: ${{ secrets.FIREBASE_SERVICE_ACCOUNT_JSON != '' && 'SET' || 'MISSING' }}"
```

---

## SECURITY BEST PRACTICES

- [ ] Use separate service accounts for CI/CD (not personal)
- [ ] Rotate keys every 90 days
- [ ] Limit API key permissions (App Store Connect: App Manager only)
- [ ] Never commit secrets to repository
- [ ] Use GitHub Environments for production protection
- [ ] Enable Required Reviewers for production deployments

---

## FASTLANE CONFIGURATION

### Appfile (fastlane/Appfile)
```ruby
app_identifier("com.neyesem.NeYesem")
apple_id("your-apple-id@email.com")
team_id("YOUR_TEAM_ID")
itc_team_id("YOUR_ITC_TEAM_ID")
```

### Match Setup (First Time)
```bash
fastlane match appstore --readonly false
# Set MATCH_PASSWORD in GitHub Secrets
```

---

## WORKFLOW USAGE

### CI/CD Workflow uses these secrets automatically:
- APP_STORE_CONNECT_API_KEY / KEY_ID / ISSUER
- For: upload_to_testflight, deliver, pilot
- FIREBASE_SERVICE_ACCOUNT_JSON
- For: firebase deploy, crashlytics upload

### Manual Trigger
```bash
gh workflow run ci-cd.yml -f build_type=beta
gh workflow run ci-cd.yml -f build_type=release
```

---

## TROUBLESHOOTING

| Error | Solution |
|-------|----------|
| Invalid API key | Regenerate App Store Connect API key, re-encode |
| Permission denied | Ensure API key has App Manager/Admin role |
| Firebase deploy failed | Check service account has Functions/Firestore/Storage admin roles |
| Match certificate not found | Run `fastlane match appstore` locally first |

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 GitHub Secrets Guide*