# NeYesem iOS App - FIREBASE DEPLOY GUIDE

**Version:** 1.0.0  
**Date:** 2026-08-06  
**Project ID:** neyesem-app (replace with your Firebase project ID)

---

## PREREQUISITES

- [ ] Firebase CLI installed: `npm install -g firebase-tools`
- [ ] Logged in: `firebase login`
- [ ] Project selected: `firebase use neyesem-app`
- [ ] Blaze plan enabled (required for Cloud Functions)
- [ ] Node.js 18+ installed

---

## 1. FIREBASE FUNCTIONS DEPLOY

### Build Functions
```bash
cd functions
npm install
npm run build
```

### Deploy Functions
```bash
firebase deploy --only functions
# Or specific functions
firebase deploy --only functions:aiChef,functions:vision
```

### Verify Deployment
```bash
firebase functions:list
firebase functions:log --only aiChef
firebase functions:log --only vision
```

### Expected Functions
| Function | Trigger | Region | Description |
|----------|---------|--------|-------------|
| aiChef | HTTPS Callable | europe-west1 | AI recipe generation (Vertex AI Gemini Pro) |
| vision | HTTPS Callable | europe-west1 | Image analysis (Google Cloud Vision) |

---

## 2. FIRESTORE SECURITY RULES DEPLOY

### Deploy Rules
```bash
# Test with emulator first
firebase emulators:start --only firestore

# Deploy to production
firebase deploy --only firestore:rules
```

### Verify Rules
```bash
firebase firestore:rules:get
```

---

## 3. FIRESTORE INDEXES

### Deploy Indexes
```bash
firebase deploy --only firestore:indexes
```

---

## 4. FIREBASE AUTH CONFIGURATION

- [ ] Anonymous auth ENABLED
- [ ] Email/Password auth ENABLED
- [ ] Authorized domains configured

---

## 5. CLOUD STORAGE CONFIGURATION

### CORS Configuration
```bash
gsutil cors set cors.json gs://neyesem-app.appspot.com
```

### Deploy Storage Rules
```bash
firebase deploy --only storage
```

---

## 6. CLOUD MESSAGING (FCM) SETUP

### APNs Configuration
1. Apple Developer Console > Keys > Create "APNs Auth Key"
2. Download .p8 file (save securely)
3. Note Key ID and Team ID

### Firebase Console > Cloud Messaging
- [ ] APNs Authentication Key uploaded
- [ ] Key ID entered
- [ ] Team ID entered
- [ ] Bundle ID verified

---

## 7. CRASHLYTICS SETUP

- [ ] Enable Crashlytics in Firebase Console
- [ ] dSYM Upload configured
- [ ] Xcode run script phase added

---

## 8. APP CHECK SETUP

- [ ] DeviceCheck provider registered (minimum)
- [ ] App Attest provider registered (recommended)
- [ ] Xcode AppCheckProviderFactory configured

---

## 9. VERTEX AI (GEMINI PRO) SETUP

- [ ] Vertex AI API enabled in Google Cloud
- [ ] Service account created with Vertex AI User role
- [ ] Service account key configured in Functions

---

## 10. GOOGLE CLOUD VISION SETUP

- [ ] Cloud Vision API enabled
- [ ] API Key created and restricted
- [ ] Configured in Functions environment

---

## 11. DEPLOYMENT CHECKLIST SUMMARY

| Component | Command | Status |
|-----------|---------|--------|
| Functions | firebase deploy --only functions | [ ] |
| Firestore Rules | firebase deploy --only firestore:rules | [ ] |
| Firestore Indexes | firebase deploy --only firestore:indexes | [ ] |
| Storage Rules | firebase deploy --only storage | [ ] |
| All at once | firebase deploy | [ ] |

---

## 12. POST-DEPLOYMENT VERIFICATION

### Function Testing
```bash
# Test functions with curl or Firebase Console
```

### Firestore Rules Testing
- Use Firebase Console > Firestore > Rules > Playground

### App Check Verification
- Check Firebase Console > App Check > Metrics

---

## 13. ROLLBACK PROCEDURES

```bash
# Functions rollback
firebase functions:list --details
firebase functions:delete FUNCTION_NAME --force

# Firestore Rules rollback
firebase firestore:rules:list
firebase firestore:rules:release RULESET_NAME
```

---

## 14. MONITORING & ALERTS

- [ ] Functions logs & metrics
- [ ] Firestore usage & performance
- [ ] Crashlytics issues
- [ ] App Check request metrics

---

## 15. COST ESTIMATION (Monthly)

| Service | Free Tier | Estimated Cost |
|---------|-----------|----------------|
| Authentication | 50k MAU | Free |
| Firestore | 50k reads, 20k writes/day | ~$5-15 |
| Cloud Functions | 2M invocations | ~$0-10 |
| Cloud Storage | 5 GB | ~$0-5 |
| Cloud Messaging | Unlimited | Free |
| Crashlytics | Unlimited | Free |
| App Check | 10k requests/day | Free |
| Vertex AI | Pay per 1k chars | ~$10-50 |
| Cloud Vision | 1k units free | ~$0-10 |

**Total Estimated:** $15-90/month

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 Firebase Deploy Guide*