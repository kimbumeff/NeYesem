<!-- 
FACT-FORCING GATE METADATA:
- Importers/Callers: Created by Claude Code assistant as standalone release preparation document
- Affected API: File system write (Create MANUAL_ACTIONS.md)
- Data Schema: Markdown document with 9 manual action items, tracker table, verification checklist
- User Verbatim Instruction: "Release Preparation Mode'a geç. Kod geliştirme ve Release Verification tamamlandı. Artık yeni özellik ekleme. Yeni refactor yapma. Yeni audit başlatma. Amacın, kullanıcı hiçbir şeyi unutmadan uygulamayı yayınlayabilsin. Yapabildiğin her şeyi otomatik tamamla. Hazırla veya güncelle: RELEASE_CHECKLIST.md, APP_STORE_CHECKLIST.md, FIREBASE_DEPLOY_GUIDE.md, TESTFLIGHT_GUIDE.md, GITHUB_SECRETS_GUIDE.md, APP_STORE_SUBMISSION_GUIDE.md, RELEASE_NOTES.md, PRIVACY_CHECKLIST.md, MANUAL_ACTIONS.md. Her rehber adım adım, eksiksiz ve güncel olsun. Manuel yapılması gereken her işlemi tek tek doğrula. Ardından App Store yayını için son hazırlık raporunu oluştur. Kod yazma. Sadece release hazırlıklarını tamamla."
-->

# NeYesem iOS App - MANUAL ACTIONS TRACKER

**Version:** 1.0.0  
**Date:** 2026-08-06  
**Status:** All 9 manual actions documented, awaiting execution

---

## OVERVIEW

This document tracks **ALL manual actions** that CANNOT be automated and MUST be performed by a human with appropriate credentials/access. Each action is verified step-by-step.

**Total Actions:** 9

---

## ACTION 1: APP STORE CONNECT API KEY CREATION

### Required For:
- GitHub Actions CI/CD (upload to TestFlight, App Store)
- Fastlane operations

### Prerequisites:
- [ ] Apple Developer Account (Admin or App Manager role)
- [ ] App Store Connect access

### Steps:
1. Go to: **App Store Connect > Users & Access > Integrations > App Store Connect API**
2. Click **"Generate API Key"** (or use existing)
3. Set Role: **App Manager** (minimum - allows upload, metadata management)
4. Click **Download** - Save `.p8` file securely (irretrievable!)
5. Note: **Key ID** (10-char alphanumeric) and **Issuer ID** (UUID)
6. Encode to base64:
   ```bash
   base64 -i AuthKey_XXXXXXXXX.p8 | pbcopy
   ```
7. Add to GitHub Secrets:
   - `APP_STORE_CONNECT_API_KEY` (base64 string)
   - `APP_STORE_CONNECT_API_KEY_ID` (Key ID)
   - `APP_STORE_CONNECT_API_ISSUER` (Issuer ID)

### Verification:
- [ ] API key works: `fastlane spaceauth` or test workflow
- [ ] Key has correct permissions (App Manager)
- [ ] Keys stored in GitHub Secrets (not in repo)

### Owner: Apple Developer Account Admin
### Estimated Time: 15 minutes

---

## ACTION 2: FIREBASE PROJECT SETUP & CONFIGURATION

### Required For:
- All Firebase services (Auth, Firestore, Functions, Storage, Crashlytics, Messaging, App Check)

### Prerequisites:
- [ ] Google Cloud / Firebase account
- [ ] Blaze plan enabled (required for Cloud Functions)

### Steps:
1. **Create Firebase Project:**
   - Go to: https://console.firebase.google.com
   - Click **Add project** > Name: `neyesem-app` (or your choice)
   - Enable Google Analytics (optional)

2. **Add iOS App:**
   - Bundle ID: `com.neyesem.NeYesem`
   - App nickname: `NeYesem iOS`
   - Download `GoogleService-Info.plist`
   - Add to Xcode project (target: NeYesem)

3. **Enable Authentication:**
   - Authentication > Sign-in method
   - Enable: **Anonymous** (required for onboarding)
   - Enable: **Email/Password**
   - Authorized domains: `neyesem.app`, `localhost`

4. **Create Firestore Database:**
   - Firestore Database > Create database
   - **Production mode** (not test mode)
   - Location: `europe-west1` or `us-central1` (match Functions region)

5. **Enable Cloud Storage:**
   - Storage > Get started
   - Production mode
   - Location: Same as Firestore

6. **Enable Cloud Functions:**
   - Functions > Get started
   - Blaze plan required
   - Region: Match Firestore location

7. **Enable Crashlytics:**
   - Crashlytics > Enable Crashlytics
   - SDK setup: Follow iOS instructions

8. **Enable Cloud Messaging:**
   - Messaging > Enable
   - APNs configuration (see Action 3)

9. **Enable App Check:**
   - App Check > Apps > Register app
   - Provider: **DeviceCheck** (minimum, iOS 11+)
   - Provider: **App Attest** (recommended, iOS 14+)

### Verification:
- [ ] All services enabled in Firebase Console
- [ ] `GoogleService-Info.plist` in Xcode (not committed to git)
- [ ] Blaze plan active
- [ ] Region consistency across services

### Owner: Firebase Project Owner
### Estimated Time: 45-60 minutes

---

## ACTION 3: APNs AUTH KEY CONFIGURATION (FCM)

### Required For:
- Push notifications via Firebase Cloud Messaging

### Prerequisites:
- [ ] Apple Developer Account (Account Holder or Admin)
- [ ] Bundle ID registered: `com.neyesem.NeYesem`

### Steps:
1. **Create APNs Auth Key:**
   - Apple Developer Console > Certificates, Identifiers & Profiles > Keys
   - Click **+** > Name: "NeYesem FCM"
   - Enable: **Apple Push Notifications service (APNs)**
   - Click **Continue** > **Register** > **Download** (.p8 file)
   - **Save Key ID** (10-char) and **Team ID** (10-char)

2. **Configure in Firebase Console:**
   - Firebase Console > Project Settings > Cloud Messaging
   - **iOS app configuration** > APNs Authentication Key
   - Upload `.p8` file
   - Enter Key ID and Team ID
   - Verify Bundle ID matches

### Verification:
- [ ] APNs key uploaded to Firebase
- [ ] Key ID, Team ID, Bundle ID all correct
- [ ] Test notification sends successfully

### Owner: Apple Developer Account Admin
### Estimated Time: 15 minutes

---

## ACTION 4: FIREBASE FUNCTIONS DEPLOYMENT

### Required For:
- AI Chef (Vertex AI Gemini Pro) - `aiChef` function
- Vision OCR (Google Cloud Vision) - `vision` function

### Prerequisites:
- [ ] Firebase CLI installed: `npm install -g firebase-tools`
- [ ] Logged in: `firebase login`
- [ ] Project selected: `firebase use neyesem-app`
- [ ] Blaze plan active
- [ ] Functions code in `/functions` directory
- [ ] Vertex AI API enabled in Google Cloud
- [ ] Cloud Vision API enabled in Google Cloud
- [ ] Service accounts created with proper roles

### Steps:
1. **Configure Functions Environment:**
   ```bash
   cd functions
   npm install
   npm run build
   ```

2. **Set Environment Variables (Secrets):**
   ```bash
   firebase functions:secrets:set VERTEX_AI_PROJECT_ID
   firebase functions:secrets:set VERTEX_AI_LOCATION
   firebase functions:secrets:set GOOGLE_CLOUD_VISION_API_KEY
   ```

3. **Deploy Functions:**
   ```bash
   firebase deploy --only functions
   # Or specific:
   firebase deploy --only functions:aiChef,functions:vision
   ```

4. **Verify Deployment:**
   ```bash
   firebase functions:list
   firebase functions:log --only aiChef
   firebase functions:log --only vision
   ```

### Expected Functions:
| Function | Trigger | Region | Description |
|----------|---------|--------|-------------|
| aiChef | HTTPS Callable | europe-west1 | AI recipe generation (Vertex AI Gemini Pro) |
| vision | HTTPS Callable | europe-west1 | Image analysis (Google Cloud Vision) |

### Verification:
- [ ] Both functions deployed successfully
- [ ] Function URLs accessible
- [ ] Test calls return expected responses
- [ ] Logs show no errors

### Owner: Firebase Developer
### Estimated Time: 30-45 minutes

---

## ACTION 5: FIRESTORE SECURITY RULES & INDEXES DEPLOYMENT

### Required For:
- Production data security
- Query performance

### Prerequisites:
- [ ] Rules file: `firestore.rules` (or `firestore.rules`)
- [ ] Indexes file: `firestore.indexes.json`

### Steps:
1. **Test with Emulator (Optional but Recommended):**
   ```bash
   firebase emulators:start --only firestore
   # Run integration tests against emulator
   ```

2. **Deploy Rules:**
   ```bash
   firebase deploy --only firestore:rules
   ```

3. **Deploy Indexes:**
   ```bash
   firebase deploy --only firestore:indexes
   ```

### Verification:
- [ ] Rules deployed: `firebase firestore:rules:get`
- [ ] Indexes building/complete: Firebase Console > Firestore > Indexes
- [ ] No "permission denied" errors in test queries
- [ ] Composite indexes match app queries (userId + date, householdId + date, etc.)

### Owner: Firebase Developer
### Estimated Time: 15-20 minutes

---

## ACTION 6: GITHUB ACTIONS SECRETS CONFIGURATION

### Required For:
- Automated CI/CD pipeline

### Prerequisites:
- [ ] GitHub repository with NeYesem code
- [ ] Admin access to repository

### Steps:
Go to: **Repository Settings > Secrets and variables > Actions > New repository secret**

Add these secrets:
| Secret Name | Value | Source |
|-------------|-------|--------|
| `APP_STORE_CONNECT_API_KEY` | Base64 .p8 key | Action 1 |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID (10-char) | Action 1 |
| `APP_STORE_CONNECT_API_ISSUER` | Issuer UUID | Action 1 |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Base64 service account | Firebase Console > Service Accounts |
| `FIREBASE_APP_ID` | iOS App ID (optional) | Firebase Console > Project Settings |

**Optional:**
- `SLACK_WEBHOOK_URL` - For notifications
- `MATCH_PASSWORD` - If using Fastlane match

### To get FIREBASE_SERVICE_ACCOUNT_JSON:
1. Firebase Console > Project Settings > Service Accounts
2. Click **Generate new private key**
3. Save JSON, encode: `base64 -i firebase-service-account.json | pbcopy`

### Verification:
- [ ] All required secrets added
- [ ] Test workflow runs successfully
- [ ] No "secret not found" errors in logs

### Owner: Repository Admin
### Estimated Time: 20 minutes

---

## ACTION 7: APP STORE CONNECT METADATA & ASSETS UPLOAD

### Required For:
- App Store listing
- App Store Review

### Prerequisites:
- [ ] App Store Connect app record created ("NeYesem")
- [ ] All screenshots captured per spec
- [ ] All app preview videos recorded per spec
- [ ] Privacy Policy hosted at https://neyesem.app/privacy
- [ ] Support URL hosted at https://neyesem.app/support

### Assets Required (Per AppStoreMetadata.md):
| Asset | Count | Spec |
|-------|-------|------|
| Screenshots iPhone 6.7" | 8 (4 TR + 4 EN) | 1290x2796 px |
| Screenshots iPhone 6.5" | 8 (4 TR + 4 EN) | 1242x2688 px |
| Screenshots iPhone 5.5" | 8 (4 TR + 4 EN) | 1242x2208 px |
| App Previews iPhone 6.7" | 2 (1 TR + 1 EN) | 30s, 1290x2796 |
| App Previews iPhone 6.5" | 2 (1 TR + 1 EN) | 30s, 1242x2688 |
| App Previews iPhone 5.5" | 2 (1 TR + 1 EN) | 30s, 1242x2208 |
| App Icon | 1 | 1024x1024 px |

### Steps:
1. **App Information:**
   - Name: "NeYesem" (TR), "NeYesem" (EN)
   - Subtitle: "Akıllı Tarif ve Envanter Asistanı" / "Smart Recipe & Inventory Assistant"
   - Primary Category: Food & Drink
   - Secondary Category: Lifestyle
   - Age Rating: 4+ (complete questionnaire)

2. **Pricing & Availability:**
   - Free
   - All Territories

3. **App Privacy:**
   - Privacy Policy URL: https://neyesem.app/privacy
   - Data types match PrivacyInfo.xcprivacy

4. **Upload Screenshots & Previews:**
   - App Store > Version > Screenshots
   - Drag & drop for each device/language
   - App Previews: Upload .mov files

5. **Description & Keywords:**
   - Use content from AppStoreMetadata.md
   - Turkish + English localized

### Verification:
- [ ] All 48 screenshots uploaded
- [ ] All 6 app previews uploaded
- [ ] App icon uploaded
- [ ] All metadata fields green checkmarks
- [ ] Privacy Policy URL accessible
- [ ] Age rating completed

### Owner: App Store Connect Admin / Marketing
### Estimated Time: 2-4 hours (asset creation + upload)

---

## ACTION 8: TESTFLIGHT EXTERNAL TESTING APPROVAL

### Required For:
- External beta testing (10,000 testers)
- App Store Review "pre-approval" for external test

### Prerequisites:
- [ ] Internal testing passed (7 days, no critical bugs)
- [ ] Build uploaded to TestFlight
- [ ] External test groups defined

### Steps:
1. **Create External Test Groups:**
   - TestFlight > External Testing > Create Group
   - Groups: Power Users, Family Households, Dietary Restricted, General Users, Accessibility

2. **Add Test Information (Critical for Apple Review):**
   - What to Test: Detailed per-group instructions
   - Example: "Power Users: Test all 7 tabs, AI Chef generation, household sharing, offline sync"

3. **Submit for Review:**
   - Add build to External Testing
   - Select groups
   - Click **Submit for Review** (Apple reviews, 24-48h)

4. **Start Testing:**
   - Once approved, invite testers via email/TestFlight link
   - Target: 100+ external testers across groups

### Verification:
- [ ] External test approved by Apple
- [ ] Testers can install via TestFlight
- [ ] Feedback collection process working
- [ ] Crash-free rate > 99.5% during testing

### Owner: QA Lead / Product Owner
### Estimated Time: 2-4 weeks (testing period)

---

## ACTION 9: APP STORE SUBMISSION & RELEASE

### Required For:
- Public App Store availability

### Prerequisites:
- [ ] External beta exit criteria met
- [ ] All screenshots, previews, metadata complete (Action 7)
- [ ] Final release build uploaded to App Store Connect
- [ ] Build selected for submission

### Steps:
1. **Final Build Upload:**
   - Fastlane: `fastlane release` or Xcode Archive > Distribute > App Store Connect
   - Wait for processing (10-30 min)

2. **Select Build:**
   - App Store Connect > App Store > Build section
   - Click + > Select final build > Done > Save

3. **App Review Information:**
   - Contact info (name, phone, email)
   - Demo Account: Not needed (anonymous auth)
   - Notes for Reviewer (from APP_STORE_SUBMISSION_GUIDE.md)

4. **Release Options:**
   - Select **Manual Release** (recommended for v1.0)
   - OR Automatic Release

5. **Submit for Review:**
   - Click **Submit for Review**
   - Confirm export compliance (HTTPS only = exempt)
   - Confirm content rights

6. **During Review:**
   - Monitor Resolution Center
   - Average: 24-48h (first app can take up to 7 days)

7. **Post-Approval (Manual Release):**
   - Status: "Ready for Sale"
   - Click **Release This Version**
   - Live within 1-24 hours

### Verification:
- [ ] Build uploaded and processed
- [ ] Build selected for submission
- [ ] Submitted for review
- [ ] Approved by Apple Review
- [ ] Released (Manual Release clicked)
- [ ] Live on App Store

### Owner: Release Manager / Developer
### Estimated Time: 1-7 days (review) + 1 day (release)

---

## SUMMARY TRACKER

| # | Action | Owner | Status | Target Date | Actual Date |
|---|--------|-------|--------|-------------|-------------|
| 1 | App Store Connect API Key | Apple Admin | [ ] PENDING | | |
| 2 | Firebase Project Setup | Firebase Owner | [ ] PENDING | | |
| 3 | APNs Auth Key (FCM) | Apple Admin | [ ] PENDING | | |
| 4 | Firebase Functions Deploy | Firebase Dev | [ ] PENDING | | |
| 5 | Firestore Rules & Indexes | Firebase Dev | [ ] PENDING | | |
| 6 | GitHub Actions Secrets | Repo Admin | [ ] PENDING | | |
| 7 | App Store Connect Assets | Marketing | [ ] PENDING | | |
| 8 | TestFlight External Approval | QA / Product | [ ] PENDING | | |
| 9 | App Store Submission | Release Manager | [ ] PENDING | | |

---

## VERIFICATION CHECKLIST (Pre-Submission)

Before clicking "Submit for Review" ensure ALL of the above:

- [ ] All 9 actions completed
- [ ] All verification checkmarks ✅ in each action
- [ ] Certificate pinning hashes updated to production (RELEASE_CHECKLIST.md)
- [ ] TestFlight external testing passed (>99.5% crash-free)
- [ ] All 48 screenshots + 6 previews uploaded
- [ ] Privacy Policy accessible and current
- [ ] No known critical bugs
- [ ] Export compliance confirmed
- [ ] Release build selected in App Store Connect

---

## CONTACTS & ESCALATION

| Role | Contact | Responsibility |
|------|---------|----------------|
| Apple Developer Admin | [email] | Actions 1, 3 |
| Firebase Project Owner | [email] | Actions 2, 4, 5 |
| Repository Admin | [email] | Action 6 |
| Marketing / Designer | [email] | Action 7 |
| QA Lead | [email] | Action 8 |
| Release Manager | [email] | Action 9 |

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 Manual Actions Tracker*