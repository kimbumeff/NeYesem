// Importers/Callers: App Store Connect, App Review team, Marketing
// Affected API: App Store Connect API, App Review
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# App Store Submission Guide

This document provides complete step-by-step instructions for submitting NeYesem to the App Store.

## Prerequisites (All Must Be Complete)

- ✅ External Beta completed successfully (Task 1.9)
- ✅ Final Release Candidate build promoted to App Store in TestFlight
- ✅ Zero P0/P1 bugs, crash-free rate 100%
- ✅ All metadata prepared (AppStoreMetadata.md)
- ✅ Screenshots uploaded (Task 1.6) - 48 screenshots
- ✅ App Preview videos uploaded (Task 1.7) - 6 videos
- ✅ Privacy Policy URL live and accessible
- ✅ Export Compliance answered
- ✅ Age Rating completed (4+)
- ✅ Bundle ID, Version, Build Number finalized

---

## Phase 1: Final Build Verification

### 1.1 Verify Release Candidate Build

In App Store Connect → **TestFlight** → **Builds**:
1. Find the build promoted to App Store
2. Status should be **"Ready for Review"** or **"Processing for App Store"**
3. Click build → Verify:
   - Version: `1.0.0`
   - Build: `{{FINAL_BUILD_NUMBER}}`
   - Minimum iOS: `16.0` (or your deployment target)
   - Device Family: iPhone, iPad
   - Supported Languages: Turkish, English

### 1.2 Run Final Validation Checklist

```bash
# Local verification before submission
cd fastlane

# 1. Build release one more time to ensure clean
bundle exec fastlane build_release

# 2. Validate with altool (if needed)
xcrun altool --validate-app -f ./build/NeYesem-Release.ipa \
  -t ios \
  --apiKey $APP_STORE_CONNECT_API_KEY_ID \
  --apiIssuer $APP_STORE_CONNECT_API_ISSUER

# 3. Check entitlements
codesign -d --entitlements :- ./build/NeYesem-Release.ipa/Payload/NeYesem.app
```

### 1.3 Verify Critical Capabilities

- [ ] **App Groups** (if used for widgets/extensions)
- [ ] **iCloud** (CloudKit + CloudKit Dashboard configured)
- [ ] **Push Notifications** (APNs configured in Firebase)
- [ ] **App Attest / DeviceCheck** (App Check enabled)
- [ ] **Associated Domains** (for Universal Links if any)
- [ ] **Sign in with Apple** (if used - currently anonymous only)

---

## Phase 2: App Store Connect Version Setup

### 2.1 Create/Verify Version 1.0.0

In App Store Connect → **My Apps** → **NeYesem** → **App Store** tab:

1. Click **+ Version or Platform** → **iOS**
2. Version: `1.0.0`
3. If version exists, ensure it's in **"Prepare for Submission"**

### 2.2 Fill App Information (from AppStoreMetadata.md)

#### App Information
| Field | Value |
|-------|-------|
| **App Name** | NeYesem |
| **Subtitle** | Akıllı Mutfak Asistanı |
| **Bundle ID** | com.neyesem.neyesem |
| **SKU** | NEYESM-2026-001 |
| **Primary Language** | Turkish |
| **Additional Languages** | English |

#### Pricing & Availability
| Field | Value |
|-------|-------|
| **Price** | Free |
| **Availability** | All territories |
| **App Store** | Available |

### 2.3 App Privacy (Required)

**Privacy Policy URL**: `https://neyesem.app/privacy` (must be live)

**Data Types Collected** (from PrivacyInfo.xcprivacy):
- [ ] **Identifiers**: User ID, Device ID (Firebase Analytics, Crashlytics)
- [ ] **Usage Data**: Product interaction, Feature usage (Analytics)
- [ ] **Diagnostics**: Crash data, Performance (Crashlytics)
- [ ] **Location**: NOT collected (permission requested but not used)
- [ ] **Contacts**: NOT collected
- [ ] **Photos**: Camera roll access for photo scan (user-initiated)

**Tracking**: No (App Check uses DeviceCheck/App Attest, not IDFA)

### 2.4 App Store Description (from AppStoreMetadata.md)

#### Turkish (Primary)
- **Short Description** (chars): `Akıllı envanter, tarif önerileri ve alışveriş listesi ile mutfağınızı yönetin.`
- **Full Description**: [Copy from AppStoreMetadata.md Turkish section]

#### English (Secondary)
- **Short Description**: `Manage your kitchen with smart inventory, AI recipes & shopping lists.`
- **Full Description**: [Copy from AppStoreMetadata.md English section]

### 2.5 Keywords (100 char limit each)

| Language | Keywords |
|----------|----------|
| **Turkish** | `mutfak, envanter, tarif, alışveriş, barkod, yapay zeka, yemek, yiyecek, süre, takip` |
| **English** | `kitchen, inventory, recipe, shopping, barcode, AI, food, expiry, tracking` |

### 2.6 What's New (Version 1.0.0)

| Language | Text |
|----------|------|
| **Turkish** | `NeYesem'in ilk sürümüne hoş geldiniz! 🎉\n\n✨ Yeni Özellikler:\n- Akıllı envanter yönetimi (barkod, fotoğraf, sesli)\n- AI Şef ile kişiselleştirilebileceği tarif önerileri\n- Alışveriş listesi ve fiyat takibi\n- iCloud senkronizasyonu ve JSON yedekleme\n- Son kullanma tarihi uyarıları\n- Koyu/Açık mod ve erişilebilirlik desteği` |
| **English** | `Welcome to the first release of NeYesem! 🎉\n\n✨ New Features:\n- Smart inventory management (barcode, photo, voice)\n- AI Chef with personalized recipe suggestions\n- Shopping list with price tracking\n- iCloud sync and JSON backup\n- Expiry date alerts\n- Dark/Light mode and accessibility support` |

### 2.7 Screenshots & App Previews

Verify all uploaded:
- [ ] **iPhone 6.5"**: 8 screenshots TR + 8 EN = 16
- [ ] **iPhone 5.5"**: 8 screenshots TR + 8 EN = 16
- [ ] **iPad Pro 12.9"**: 8 screenshots TR + 8 EN = 16
- [ ] **App Previews**: 3 device sizes × 2 locales = 6 videos

### 2.8 App Review Information

| Field | Value |
|-------|-------|
| **Sign-in Required** | No (Anonymous auth) |
| **Demo Account** | Not needed |
| **Notes for Reviewer** | See template below |
| **Contact Information** | Your name, email, phone |

#### Reviewer Notes Template:
```
NeYesem - Smart Kitchen Assistant v1.0.0

## App Overview
NeYesem helps users manage food inventory, discover AI-generated recipes based on available ingredients, plan meals, and create shopping lists. Uses Firebase (Auth, Firestore, Functions, Storage, Crashlytics) and iCloud (CloudKit) for sync.

## Key Features to Test
1. **Anonymous Login**: App starts with anonymous Firebase auth - no credentials needed
2. **Inventory**: Add items via barcode (scan real products), photo (AI vision), voice (Turkish), manual
3. **Scan**: Camera permission required for barcode/photo scan
4. **AI Chef**: Calls Firebase Functions (Vertex AI Gemini Pro) - may take 3-5 seconds
5. **Meal Plan**: Weekly calendar, drag recipes to slots, generates shopping list
6. **Household**: Create/join via 6-char invite code, real-time Firestore sync
7. **iCloud Sync**: Core Data + CloudKit - works offline-first

## Test Accounts
No accounts needed - anonymous auth creates user automatically.

## Known Behaviors
- First launch: Requests Camera, Notifications, Speech Recognition permissions
- AI Chef: Requires internet (Firebase Functions)
- Scan: Requires camera permission
- Household: Requires internet (Firestore real-time)
- All data stored locally + iCloud, no personal data on Firebase except anonymous UID

## Privacy
- No PII collected
- Anonymous Firebase Auth only
- iCloud sync uses user's own iCloud account
- Privacy Policy: https://neyesem.app/privacy

## Contact
{{YOUR_NAME}} - {{YOUR_EMAIL}} - {{YOUR_PHONE}}
```

### 2.9 Age Rating

Complete **App Store** → **App Information** → **Age Rating**:
- [ ] All questions answered honestly
- **Target Result**: 4+ (No objectionable content)
- No gambling, alcohol, drugs, violence, sexual content, etc.

### 2.10 Export Compliance

**App Store** → **App Information** → **Export Compliance**:
- [ ] **Uses Encryption**: YES (Firebase TLS, CloudKit encryption, Keychain)
- [ ] **Exempt**: YES - Qualifies for exemption under Mass Market (App Store distribution)
- **Document**: `ITSAppUsesNonExemptEncryption = false` in Info.plist (or handle in code)

---

## Phase 3: Submit for Review

### 3.1 Final Checks

In App Store Connect → **App Store** → **Version 1.0.0**:

1. **Status**: Should show **"Prepare for Submission"**
2. Click **Save** after each section
3. All sections show **green checkmarks**
4. Click **"Submit for Review"**

### 3.2 Submission Options

| Option | Setting | Reason |
|--------|---------|--------|
| **Automatic Release** | OFF | Manual release after approval |
| **Phased Release** | ON | 7-day gradual rollout (recommended) |
| **Submit for Review** | Click | Starts review process |

### 3.3 Confirmation

After submission:
- Status changes to **"Waiting for Review"**
- Email confirmation sent
- Review typically starts within 24-48 hours

---

## Phase 4: During Review

### 4.1 Monitor Review Status

Check App Store Connect daily:
- **Waiting for Review** → **In Review** → **Pending Developer Release** / **Rejected**

### 4.2 If Rejected (Common Reasons & Fixes)

| Rejection Reason | Fix |
|------------------|-----|
| **Guideline 2.1** - Crashes/bugs | Fix crash, upload new build, resubmit |
| **Guideline 5.1.1** - Privacy Policy | Ensure URL accessible, policy complete |
| **Guideline 5.1.2** - Data Use | Update PrivacyInfo.xcprivacy, resubmit |
| **Guideline 4.2** - Minimum Functionality | Ensure all features work, not just placeholder |
| **Guideline 2.3.1** - Hidden Features | Remove any test/debug code |
| **Guideline 3.2** - Business Model | Free app - no IAP issues |

### 4.3 Responding to Rejection

1. Read **Resolution Center** message carefully
2. Fix issue in code
3. Increment build: `bundle exec fastlane increment_build`
4. Push to main → CI/CD uploads new build
5. In App Store Connect: Select new build → **Submit New Build**
6. Reply in Resolution Center: "Fixed in build {{NEW_BUILD}}"

---

## Phase 5: Approval & Release

### 5.1 Approval Notification

- Email: "Your app has been approved"
- Status: **"Pending Developer Release"** (if manual) or **"Ready for Sale"** (if auto)

### 5.2 Manual Release

If **Automatic Release** was OFF:
1. Go to version page
2. Click **"Release This Version"**
3. App goes live within 1-24 hours globally

### 5.3 Phased Release (If Enabled)

- Day 1: 1% of users
- Day 2: 2%
- Day 3: 5%
- Day 4: 10%
- Day 5: 20%
- Day 6: 50%
- Day 7: 100%
- Can pause anytime if issues found

---

## Phase 6: Post-Launch

### 6.1 Launch Day Checklist

- [ ] App live on App Store (search "NeYesem")
- [ ] Product page displays correctly (screenshots, description, videos)
- [ ] No crash reports in first hour (Crashlytics)
- [ ] Firebase Functions responding (AI Chef, Vision)
- [ ] Test download on personal device
- [ ] Monitor App Store Connect → **App Analytics**

### 6.2 First Week Monitoring

| Metric | Target | Check Frequency |
|--------|--------|-----------------|
| Crash-free rate | > 99.5% | Hourly (Crashlytics) |
| Downloads | Track | Daily (App Store Connect) |
| Reviews/Rating | > 4.0 ⭐ | Daily |
| ANR Rate | < 0.5% | Daily (Play Console equivalent) |
| Function Errors | < 1% | Daily (Firebase Console) |

### 6.3 Marketing Launch

- [ ] Social media announcement
- [ ] Press kit distribution
- [ ] Website update (neyesem.app)
- [ ] Email to beta testers: "We're live!"

---

## Phase 7: Emergency Procedures

### 7.1 Critical Bug Post-Launch

If P0 bug found after release:
1. **Expedited Review Request**: App Store Connect → **App Review** → **Request Expedited Review**
   - Reason: "Critical bug affecting users"
   - Usually granted within 24 hours
2. Fix bug → New build → Submit for Expedited Review

### 7.2 Remove from Sale (Last Resort)

App Store Connect → **Pricing and Availability** → **Remove from Sale**
- App unavailable within hours
- Re-enable when fixed

---

## Checklist for Completion

### Pre-Submission
- [ ] Final RC build promoted to App Store
- [ ] All metadata filled (Info, Privacy, Description, Keywords, What's New)
- [ ] Screenshots uploaded (48 total)
- [ ] App Previews uploaded (6 total)
- [ ] Age Rating completed (4+)
- [ ] Export Compliance answered
- [ ] Reviewer notes added
- [ ] Privacy Policy URL live

### Submission
- [ ] Clicked "Submit for Review"
- [ ] Status: "Waiting for Review"
- [ ] Automatic Release: OFF
- [ ] Phased Release: ON

### During Review
- [ ] Monitored daily
- [ ] Ready to respond to rejection within 24h

### Post-Approval
- [ ] Released manually (or auto)
- [ ] Phased release monitored
- [ ] Launch day verification complete
- [ ] Marketing announced

---

## Timeline

| Phase | Duration |
|-------|----------|
| Final Build Verification | 1 day |
| App Store Connect Setup | 2-3 hours |
| Submit for Review | 15 minutes |
| Review Wait | 24-48 hours (typical) |
| In Review | Few hours to 1 day |
| Approval → Release | 1-24 hours |
| **Total** | **2-4 days typical** |

---

## References

- [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [App Store Connect Help - Submit for Review](https://help.apple.com/app-store-connect/#/devc8c6e8b3)
- [App Review Process](https://developer.apple.com/app-store/review/)
- [Phased Release](https://help.apple.com/app-store-connect/#/devc0c6e8b3)
- [Expedited Review](https://developer.apple.com/contact/app-store/?topic=expedite)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.10)*