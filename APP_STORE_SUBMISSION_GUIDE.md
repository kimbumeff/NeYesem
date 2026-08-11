# NeYesem iOS App - APP STORE SUBMISSION GUIDE

**Version:** 1.0.0  
**Date:** 2026-08-06  
**App Store Connect:** NeYesem (com.neyesem.NeYesem)

---

## PRE-SUBMISSION CHECKLIST

### All Assets Ready
- 48 Screenshots uploaded (3 devices x 2 languages x 8 screens)
- 6 App Preview videos uploaded (3 devices x 2 languages x 30s)
- App Icon (1024x1024) uploaded in App Store Connect
- Privacy Policy URL accessible: https://neyesem.app/privacy
- Support URL accessible: https://neyesem.app/support
- Marketing URL accessible: https://neyesem.app

### Build Ready
- Final Release Candidate build uploaded to TestFlight
- Build tested externally for 2-4 weeks
- Crash-free rate > 99.5%
- No critical/unfixed bugs
- Build selected in App Store Connect > Version > Build

### Metadata Complete
- App Name: NeYesem (both languages)
- Subtitle: Akıllı Tarif ve Envanter Asistanı / Smart Recipe & Inventory Assistant
- Description: Complete (both languages)
- Keywords: Complete (both languages, 100 char limit)
- Support/Marketing/Privacy URLs: Set
- Category: Food & Drink (Primary), Lifestyle (Secondary)
- Age Rating: 4+ (questionnaire completed)
- Pricing: Free, All Territories
- In-App Purchases: None
- Export Compliance: Uses encryption (HTTPS only), Exempt

---

## SUBMISSION PROCESS

### Step 1: Prepare for Submission
1. App Store Connect > My Apps > NeYesem
2. Select version 1.0.0 (or create new version)
3. Verify all metadata tabs show green checkmarks
4. Pricing and Availability > Confirm Free, All Territories

### Step 2: Select Build
1. App Store tab > Build section
2. Click + > Select Release Candidate build
3. Build should show "Valid" status
4. Click Done > Save

### Step 3: App Review Information
1. Scroll to App Review Information
2. Contact Information: Enter your name, phone, email
3. Demo Account: Not required (anonymous auth)
4. Notes for Reviewer:

```
NeYesem - Smart Kitchen Assistant

Key Information:
- Uses Anonymous Firebase Auth (no login required)
- Camera: Barcode scanning (NSCameraUsageDescription)
- Photo Library: Product photos (NSPhotoLibraryUsageDescription)
- Microphone: Voice input (NSMicrophoneUsageDescription)
- Face ID/Touch ID: Sensitive operations (NSFaceIDUsageDescription)
- iCloud CloudKit: Offline-first sync
- Firebase Functions: AI recipe generation (Vertex AI)

All permissions have valid usage descriptions.
No account creation needed - works immediately on launch.
Test with: Just open app and start adding items!
```

### Step 4: Release Options
1. Automatic Release: After approval, goes live automatically
2. Manual Release: You click "Release" after approval (recommended for v1.0)
3. Phased Release: 7-day gradual rollout (optional)

### Step 5: Submit for Review
1. Click Submit for Review (top right)
2. Confirm export compliance
3. Confirm content rights
4. Click Submit

---

## DURING REVIEW

### Timeline
- Average: 24-48 hours
- First app: Can take longer (up to 7 days)
- Expedited: Available for critical bug fixes

### Common Rejection Reasons & Mitigations

| Reason | Prevention |
|--------|------------|
| Guideline 2.1 - App crashes | TestFlight external testing completed |
| Guideline 4.2 - Minimum functionality | All core features implemented |
| Guideline 5.1.1 - Data collection | Privacy Policy + PrivacyInfo.xcprivacy match |
| Guideline 5.2.1 - Camera/Mic usage | Usage descriptions in Info.plist |
| Guideline 5.1.1 - Face ID usage | NSFaceIDUsageDescription present |
| Guideline 2.3 - Accurate metadata | Screenshots match actual app UI |

### If Rejected
1. Read Resolution Center message carefully
2. Fix issues in code/configuration
3. Upload new build (increment build number)
4. Select new build in App Store Connect
5. Reply to Resolution Center with explanation
6. Resubmit

---

## POST-APPROVAL

### Manual Release (Recommended for v1.0)
1. App Store Connect > Version status: "Ready for Sale"
2. Click Release This Version
3. Confirm release
4. App goes live within 1-24 hours

### Automatic Release
- App goes live automatically after approval

### Phased Release (Optional)
1. After approval, edit version
2. Enable Phased Release for Automatic Updates
3. 7-day gradual rollout

---

## POST-LAUNCH MONITORING (First 48 Hours)

### Crashlytics
- Crash-free users > 99.5%
- No new critical crashes
- Monitor "Latest Release" filter

### App Store Connect
- App Analytics > Overview
- Ratings & Reviews > Monitor new reviews
- Sales & Trends > Downloads

### Firebase Console
- Functions > Logs & Errors
- Firestore > Usage & Quota
- Crashlytics > Issues

### User Feedback Channels
- App Store reviews (respond to critical issues)
- Support email: support@neyesem.app
- Social media mentions

---

## HOTFIX PROCESS (If Critical Issue Found)

1. Fix in codebase
2. Increment build number (not version): 1.0.0 Build 2
3. Archive & Upload to TestFlight
4. Internal test (1 day minimum)
5. Select new build in App Store Connect
6. Submit Updated Build for review
7. Release after approval

---

## VERSION LIFECYCLE

1.0.0 (Build 1) -> Submitted
1.0.0 (Build 2) -> Hotfix if needed during review
1.0.0 (Build N) -> Approved -> Released

1.0.1 -> First update (bug fixes)
1.1.0 -> Feature update
2.0.0 -> Major update

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 App Store Submission Guide*