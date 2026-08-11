# NeYesem iOS App - PRIVACY CHECKLIST

**Version:** 1.0.0  
**Date:** 2026-08-06  
**App:** NeYesem (com.neyesem.NeYesem)

---

## APP PRIVACY REPORT (App Store Connect)

### Data Collected

#### Contact Info
- [ ] **Email Address** - Collected via Firebase Auth (Email/Password signup)
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
  - [ ] Shared with third parties: NO (Firebase only)

#### Identifiers
- [ ] **User ID** (Firebase Auth UID) - Primary account identifier
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Device ID** (Firebase Installation ID / FCM Token)
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO

#### Usage Data
- [ ] **Product Interaction** - Feature usage analytics (Firebase Analytics)
  - [ ] Linked to user identity: YES (via User ID)
  - [ ] Used for tracking: NO
- [ ] **Crash Logs** - Crashlytics automatic collection
  - [ ] Linked to user identity: YES (via Installation ID)
  - [ ] Used for tracking: NO
- [ ] **Performance Metrics** - App launch time, network latency
  - [ ] Linked to user identity: NO (aggregated)
  - [ ] Used for tracking: NO

#### User Content
- [ ] **Inventory Items** - User's food items, quantities, locations
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
  - [ ] Stored in: Firestore (user-scoped), Core Data (local)
- [ ] **Shopping Lists** - User's shopping items
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Recipes** - User-generated and AI-generated recipes
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Meal Plans** - Weekly meal schedules
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Household Data** - Shared inventory, lists, plans
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Preferences** - Dietary, allergies, disliked ingredients
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO
- [ ] **Scan History** - Barcode/photo scan records
  - [ ] Linked to user identity: YES
  - [ ] Used for tracking: NO

#### Diagnostics
- [ ] **Crash Data** - Crashlytics (stack traces, device info, app state)
  - [ ] Linked to user identity: YES (Installation ID)
  - [ ] Used for tracking: NO
- [ ] **Performance Data** - Firebase Performance (optional, not enabled)
  - [ ] Linked to user identity: NO

---

## DATA NOT COLLECTED

- [ ] **Precise Location** - Not requested, not used
- [ ] **Coarse Location** - Not requested, not used
- [ ] **Contacts** - Not accessed
- [ ] **Photos** - Only via system picker (user-initiated, not bulk access)
- [ ] **Camera Roll** - Not accessed directly
- [ ] **Microphone** - Only for voice input (user-initiated, not continuous)
- [ ] **Health Data** - Not accessed (prepared for future)
- [ ] **Payment Info** - No IAPs in v1.0
- [ ] **Search History** - Not logged
- [ ] **Browsing History** - Not applicable

---

## THIRD-PARTY SDKS & DATA SHARING

### Firebase (Google)
| SDK | Data Shared | Purpose |
|-----|-------------|---------|
| Firebase Auth | Email, UID, Device ID | Authentication |
| Firestore | User content (inventory, recipes, etc.) | Cloud sync |
| Cloud Functions | Prompt text, inventory context | AI recipe generation |
| Cloud Storage | Uploaded images (vision scanning) | Image processing |
| Crashlytics | Crash logs, device info | Stability monitoring |
| Cloud Messaging | FCM Token, Device ID | Push notifications |
| Analytics | Event counts, user properties (anon) | Usage analytics |
| App Check | Device attestation | Backend security |

**Data Processing Agreement:** Google Cloud DPA accepted
**Subprocessors:** Listed in Google Cloud documentation
**International Transfers:** Standard Contractual Clauses

### Apple Frameworks
| Framework | Data Access | Purpose |
|-----------|-------------|---------|
| Vision | Camera frames (on-device) | Barcode/OCR scanning |
| Speech | Audio (on-device, user-initiated) | Voice input |
| LocalAuthentication | Biometric data (on-device, Secure Enclave) | Face ID/Touch ID |
| CloudKit | User content (synced) | Cross-device sync |
| Core Data | Local storage | Offline-first persistence |

**All Apple framework processing is on-device.** No data leaves device except CloudKit sync (Apple servers, encrypted).

---

## PRIVACY MANIFEST (PrivacyInfo.xcprivacy)

### NSPrivacyAccessedAPITypes (Declared)
- [ ] **NSPrivacyAccessedAPICategoryUserDefaults** (CA92.1) - UserDefaults for preferences
- [ ] **NSPrivacyAccessedAPICategoryFileTimestamp** (E174.1) - File modification dates
- [ ] **NSPrivacyAccessedAPICategoryDiskSpace** (E174.1) - Available disk space checks
- [ ] **NSPrivacyAccessedAPICategorySystemBootTime** (35F9.1) - System boot time
- [ ] **NSPrivacyAccessedAPICategoryActiveKeyboards** (0D4E.1) - Active keyboard detection

### NSPrivacyCollectedDataTypes (Declared)
- [ ] **NSPrivacyCollectedDataTypeContactInfo** - Email
- [ ] **NSPrivacyCollectedDataTypeIdentifiers** - User ID, Device ID
- [ ] **NSPrivacyCollectedDataTypeUsageData** - Analytics, crash logs
- [ ] **NSPrivacyCollectedDataTypeUserContent** - Inventory, recipes, meal plans
- [ ] **NSPrivacyCollectedDataTypeDiagnostics** - Crash data

### NSPrivacyTracking (Declared)
- [ ] **NSPrivacyTracking** = NO - No tracking for advertising

### NSPrivacyTrackingDomains (Declared)
- [ ] None - No tracking domains

---

## USER RIGHTS & CONTROLS

### In-App Controls
- [ ] **Delete Account** - Settings > Delete Account (removes all Firestore data)
- [ ] **Export Data** - Settings > Export JSON (all user content)
- [ ] **Logout** - Settings > Sign Out (clears local auth, keeps data)
- [ ] **Disable Sync** - Settings > iCloud Sync Toggle
- [ ] **Disable Analytics** - Not implemented (Analytics is anonymous)
- [ ] **Clear Scan History** - Not implemented (planned v1.1)

### Data Retention
- [ ] **Auth Data** - Retained until account deletion
- [ ] **User Content** - Retained until account deletion or manual delete
- [ ] **Crash Logs** - 90 days (Crashlytics default)
- [ ] **Analytics Events** - 14 months (Firebase Analytics default)
- [ ] **FCM Tokens** - Until app uninstall or token refresh
- [ ] **Scan History** - Retained until manual clear or account deletion

### Account Deletion Process
1. User taps "Delete Account" in Settings
2. Biometric confirmation required
3. Firebase Auth account deleted
4. Firestore user data deleted (Cloud Function trigger)
5. CloudKit data deleted (user scope)
6. Local Core Data cleared
7. Keychain cleared
8. User signed out, returns to onboarding

---

## COMPLIANCE

### GDPR (EU)
- [ ] Lawful basis: Consent (explicit for email), Legitimate Interest (analytics)
- [ ] Data minimization: Only necessary data collected
- [ ] Right to access: Export JSON feature
- [ ] Right to deletion: Delete Account feature
- [ ] Right to portability: JSON export
- [ ] DPA with Google: Accepted
- [ ] DPA with Apple: Standard Terms
- [ ] Data Protection Officer: Not required (small scale)

### CCPA (California)
- [ ] No sale of personal information
- [ ] Right to know: Privacy Policy discloses all collection
- [ ] Right to delete: Delete Account feature
- [ ] Right to opt-out: Not applicable (no tracking/sale)
- [ ] Non-discrimination: All features available without data sharing

### KVKK (Turkey)
- [ ] Turkish Privacy Policy available
- [ ] Explicit consent for email collection
- [ ] Data localized to EU/US regions (Firebase)
- [ ] User rights honored via in-app controls

---

## PRIVACY POLICY REQUIREMENTS

### Must Include
- [ ] What data is collected (by category)
- [ ] How data is used (purpose per category)
- [ ] Third parties data is shared with (Firebase, Apple)
- [ ] Data retention periods
- [ ] User rights (access, deletion, portability)
- [ ] Contact for privacy inquiries
- [ ] Last updated date
- [ ] Children's privacy (13+ / 16+ per region)
- [ ] International transfers (SCCs)
- [ ] Security measures (encryption, pinning, keychain)

### Hosting
- [ ] URL: https://neyesem.app/privacy
- [ ] Accessible from App Store listing
- [ ] Accessible from in-app Settings
- [ ] Available in Turkish and English

---

## APP STORE CONNECT DECLARATION

### Data Collection
- [ ] We collect data from this app: YES
- [ ] Data is linked to user identity: YES (User Content, Identifiers, Contact Info, Diagnostics)
- [ ] Data is used for tracking: NO

### Data Types
All categories declared match PrivacyInfo.xcprivacy and this checklist.

### Tracking
- [ ] App does not track users across other apps/websites
- [ ] No advertising identifier (IDFA) usage
- [ ] No third-party tracking SDKs

---

## VERIFICATION BEFORE SUBMISSION

- [ ] PrivacyInfo.xcprivacy matches App Store Connect declaration
- [ ] Privacy Policy URL accessible and current
- [ ] All API categories in PrivacyInfo.xcprivacy are accurate
- [ ] No undeclared data collection in code
- [ ] No undeclared third-party SDKs
- [ ] In-app deletion/export features functional
- [ ] Analytics is configured as non-tracking
- [ ] Crashlytics configured without PII in custom keys

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 Privacy Checklist*