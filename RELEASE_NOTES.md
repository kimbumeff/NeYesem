# NeYesem iOS App - RELEASE NOTES

**Version:** 1.0.0  
**Build:** 1  
**Release Date:** 2026-08-06  
**Minimum iOS:** 17.0

---

## OVERVIEW

NeYesem 1.0.0 is the initial release of your smart kitchen assistant. It transforms how you manage food inventory, discover recipes, plan meals, and shop for groceries - all powered by AI.

---

## KEY FEATURES

### Smart Inventory Management
- Add items via barcode scan, voice command, or manual entry
- Track expiry dates with visual alerts to prevent food waste
- Organize by location - Pantry, Fridge, Freezer
- Rich item details - Quantity, unit, brand, category, nutritional score
- Turkish voice recognition for hands-free item entry

### AI Chef - Intelligent Recipe Generation
- Vertex AI (Gemini Pro) powered recipe creation
- Context-aware recipes from your actual inventory
- Quick presets - Quick Meal, Low Calorie, Vegetarian
- Custom queries - "What can I make with tomato and cheese?"
- Dietary preferences - Vegetarian, Vegan, Gluten-Free, Keto, Halal, etc.
- Allergy & dislike filters - Automatically excludes problematic ingredients
- Complete recipes with ingredients, steps, nutrition, allergens, cook time

### Weekly Meal Planning
- Visual week calendar - Breakfast, Lunch, Dinner, Snacks
- Recipe picker with filters (diet, time, difficulty, ingredients)
- Auto-generate shopping list from meal plan with quantity consolidation
- Household sync - Shared meal plans with family members

### Product Scanning & Recognition
- Barcode scanner (Vision Framework) - EAN-13, UPC, QR codes
- Photo recognition - Snap product photo, get ingredients via OCR
- OpenFoodFacts integration - 3M+ product database with Turkish localization
- Auto-fill item details from scanned products

### Household Sharing
- Create/join households with 6-character invite codes
- Role-based permissions - Owner, Admin, Member
- Shared inventory - See what's at home before shopping
- Shared shopping list - Real-time collaborative lists
- Shared meal plans - Family meal coordination

### Backup & Sync
- iCloud CloudKit - Automatic cross-device sync (offline-first)
- JSON Export/Import - Manual backup to Files app or share
- Local-first architecture - Works fully offline

---

## TECHNICAL HIGHLIGHTS

- SwiftUI + MVVM with @MainActor for thread safety
- Clean Architecture - Protocol-oriented, testable services
- Firebase - Auth, Firestore, Functions, Storage, Crashlytics, Messaging
- Core Data + CloudKit - Robust offline-first persistence
- Comprehensive testing - 275+ unit tests, 24 UI tests (TR/EN)
- CI/CD - GitHub Actions + Fastlane automated pipeline

---

## LOCALIZATION

- Turkish (Primary) - Full UI, Voice Recognition, OpenFoodFacts TR
- English - Full UI, Voice Recognition fallback
- Dynamic Type - Accessibility text size support
- RTL Ready - Architecture supports future Arabic/Hebrew

---

## ACCESSIBILITY

- VoiceOver labels on all interactive elements
- Dynamic Type support throughout
- High contrast colors (Dark/Light mode)
- Sufficient touch targets (44x44pt minimum)
- Screen reader optimized navigation

---

## PRIVACY & SECURITY

- Anonymous authentication - No personal info required to start
- Certificate pinning - SHA256 SPKI validation on all Firebase endpoints
- Biometric authentication - Face ID/Touch ID for sensitive operations
- Keychain storage - Secure token and credential management
- App Check - DeviceCheck/App Attest for backend protection
- No tracking - No third-party analytics or advertising SDKs

---

## KNOWN LIMITATIONS (v1.0.0)

- iPad/macOS Catalyst not optimized (iPhone only)
- Social sharing (recipe community) planned for v1.1
- iOS Widgets / Live Activities planned for v1.1
- Apple Watch app planned for v1.1
- HealthKit integration planned for v1.1
- SharePlay cooking sessions planned for v1.1
- In-App Purchase infrastructure prepared but no IAPs in v1.0

---

## SYSTEM REQUIREMENTS

- iOS 17.0+
- iPhone (iPad runs in compatibility mode)
- Internet required for: AI Chef, barcode lookup, sync, backup
- Camera permission for barcode/photo scanning
- Microphone permission for voice input
- Face ID/Touch ID optional for enhanced security
- iCloud optional for cross-device sync

---

## SUPPORT

- Email: support@neyesem.app
- Website: https://neyesem.app
- Privacy Policy: https://neyesem.app/privacy
- App Store: Search "NeYesem"

---

*NeYesem v1.0.0 - Making every meal smarter*  
*Generated: 2026-08-06*