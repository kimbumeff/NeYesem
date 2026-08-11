// Importers/Callers: App Store Connect, TestFlight testers, CI/CD pipeline
// Affected API: App Store Connect TestFlight API, Fastlane pilot/upload_to_testflight
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# TestFlight Internal Beta Guide

This document provides step-by-step instructions for running a TestFlight Internal Beta for NeYesem.

## Prerequisites

- ✅ App builds successfully (CI/CD build job passes)
- ✅ Screenshots uploaded to App Store Connect (Task 1.6)
- ✅ App Preview videos uploaded (Task 1.7) - optional but recommended
- ✅ `APP_STORE_CONNECT_API_KEY` secrets configured (Task 1.2)
- ✅ Bundle ID registered in App Store Connect
- ✅ Version 1.0.0 created in App Store Connect

---

## Phase 1: Prepare Build for TestFlight

### 1.1 Version & Build Number

Update version in Xcode project or via Fastlane:

```bash
# Option A: Fastlane (automated)
cd fastlane
bundle exec fastlane increment_build
# or for version bump:
bundle exec fastlane increment_patch  # 1.0.0 -> 1.0.1
bundle exec fastlane increment_minor  # 1.0.0 -> 1.1.0
bundle exec fastlane increment_major  # 1.0.0 -> 2.0.0

# Option B: Manual in Xcode
# Select NeYesem target → General → Version/Build
```

### 1.2 Build Release IPA

```bash
# Local build test
cd fastlane
bundle exec fastlane build_release

# Verify output
ls -la ./build/NeYesem-Release.ipa
```

### 1.3 Validate Build Locally

```bash
# Check IPA contents
unzip -l ./build/NeYesem-Release.ipa | head -20

# Verify entitlements
codesign -d --entitlements :- ./build/NeYesem-Release.ipa/Payload/NeYesem.app

# Verify provisioning profile
security cms -D -i ./build/NeYesem-Release.ipa/Payload/NeYesem.app/embedded.mobileprovision
```

---

## Phase 2: Upload to TestFlight

### 2.1 Via Fastlane (Automated - Recommended)

The CI/CD pipeline already has this configured. Trigger manually:

```bash
# With environment variables set
export APP_STORE_CONNECT_API_KEY_ID="YOUR_KEY_ID"
export APP_STORE_CONNECT_API_ISSUER="YOUR_ISSUER_ID"
export APP_STORE_CONNECT_API_KEY="YOUR_BASE64_KEY"
export CHANGELOG="Internal beta v1.0.0 build 1 - Initial TestFlight release"

cd fastlane
bundle exec fastlane beta
```

### 2.2 Via GitHub Actions (CI/CD)

Push to main branch with version bump:

```bash
git tag v1.0.0-1
git push origin main --tags
```

This triggers the `deploy-testflight` job automatically.

### 2.3 Manual Upload (Fallback)

1. Go to [App Store Connect](https://appstoreconnect.apple.com)
2. My Apps → NeYesem → TestFlight tab
3. Click **+** next to **Builds**
4. Drag and drop `NeYesem-Release.ipa`
5. Wait for processing (5-15 minutes)

---

## Phase 3: Configure Internal Testing

### 3.1 Add Internal Testers

In App Store Connect → TestFlight → **Internal Testing**:

1. Click **App Store Connect Users** (left sidebar)
2. Click **+** to add users
3. Enter Apple ID emails of team members
4. Assign **App Manager** or **Developer** role
5. They receive email invitation

**Required Internal Testers (5-10):**
- [ ] Product Manager
- [ ] Lead Developer
- [ ] QA Engineer
- [ ] Designer
- [ ] Backend Engineer (Firebase Functions)
- [ ] DevOps (CI/CD)
- [ ] Turkish native speaker (localization QA)
- [ ] English native speaker (localization QA)

### 3.2 Create Test Groups (Optional)

For organized testing:
- **Core Team**: All features
- **Localization**: TR/EN only
- **Firebase Features**: AI Chef, Vision, Sync
- **Edge Cases**: Offline, error states

### 3.3 Set Testing Criteria

Add to TestFlight **What to Test** section:

```markdown
## NeYesem v1.0.0 Build 1 - Internal Beta Test Plan

### 🎯 Priority: CRITICAL (Must Pass)
- [ ] App launches without crash (cold/warm start)
- [ ] Anonymous Firebase Auth works
- [ ] All 7 tabs navigate correctly
- [ ] Inventory: Add/Edit/Delete items (manual, barcode, photo, voice)
- [ ] Scan: Camera permission, barcode scan, photo recognition
- [ ] Recipes: List, filter, detail view, favorite
- [ ] AI Chef: Quick actions, custom query, save recipe
- [ ] Meal Plan: Week nav, add meal, recipe picker, shopping list gen
- [ ] Shopping List: Toggle, sort, share, add item
- [ ] Settings: iCloud backup/restore, household create/join, language

### 🔥 Priority: HIGH (Should Pass)
- [ ] Dark mode: All screens render correctly
- [ ] Localization: TR/EN strings complete, no hardcoded text
- [ ] Accessibility: VoiceOver navigation, Dynamic Type
- [ ] Offline mode: Core Data works, CloudKit sync when online
- [ ] Push notifications: Expiry alerts, reminder permissions
- [ ] Household: Create, join via code, member roles, real-time sync
- [ ] AI Functions: generateRecipe, processImage return valid data

### 📱 Device Matrix (Test on at least 3)
- [ ] iPhone 15 Pro Max (iOS 17+)
- [ ] iPhone 14 (iOS 17+)
- [ ] iPhone SE 3rd gen (iOS 16+)
- [ ] iPad Pro 12.9" (iPadOS 17+)
- [ ] Simulator iPhone 16 (iOS 18)

### 🐛 Known Issues to Verify Fixed
- [ ] RecipeDetailView cookTimeMinutes consistent across views
- [ ] RecipeListView renders in RecipesView tabs
- [ ] MainTabView has 7 tabs in correct order
- [ ] GoogleService-Info.plist bundled correctly
```

---

## Phase 4: Conduct Beta Test (1 Week)

### 4.1 Daily Monitoring

**Check daily in App Store Connect → TestFlight:**
- [ ] Build processing status (should be "Ready to Test")
- [ ] Tester installation rate
- [ ] Crash reports (Crashlytics + Xcode Crashes organizer)
- [ ] User feedback (TestFlight feedback + screenshots)

### 4.2 Feedback Collection Template

Create `TESTFLIGHT_FEEDBACK_TEMPLATE.md` for testers:

```markdown
# TestFlight Feedback - NeYesem v1.0.0 Build {{build}}

**Tester:** {{name}}  
**Device:** {{device}} iOS {{version}}  
**Date:** {{date}}  
**Session Duration:** {{minutes}} minutes

## ✅ What Worked Well
- 
- 

## ❌ Bugs / Crashes
| Screen | Action | Expected | Actual | Severity |
|--------|--------|----------|--------|----------|
|        |        |          |        | P0/P1/P2 |

## 🎨 UI/UX Issues
| Screen | Issue | Suggestion |
|--------|-------|------------|
|        |       |            |

## 🌐 Localization (TR/EN)
- [ ] All strings translated
- [ ] No layout breaking with longer text
- [ ] Date/number formats correct

## ♿ Accessibility
- [ ] VoiceOver reads all elements
- [ ] Dynamic Type scales correctly
- [ ] Color contrast sufficient

## 🔋 Performance
- [ ] Launch time < 2s
- [ ] Scroll 60fps
- [ ] No memory warnings
- [ ] Battery impact minimal

## 📸 Screenshots/Recordings Attached
- [ ] Yes
- [ ] No
```

### 4.3 Triage Process

| Severity | Definition | Action |
|----------|------------|--------|
| **P0 - Blocker** | Crash, data loss, feature completely broken | Fix immediately, new build same day |
| **P1 - Critical** | Major feature broken, significant UX issue | Fix within 24h, new build next day |
| **P2 - Major** | Minor feature issue, visual bug | Fix within 3 days |
| **P3 - Minor** | Cosmetic, enhancement | Backlog for v1.0.1 |

---

## Phase 5: Iterate & Rebuild

### 5.1 Quick Turnaround Cycle

```bash
# 1. Fix P0/P1 issues
# 2. Increment build number
cd fastlane
bundle exec fastlane increment_build

# 3. Commit & push
git add .
git commit -m "fix: P0 crash in RecipeDetailView - build {{new_build}}"
git push origin main

# 4. CI/CD auto-builds and uploads to TestFlight
# 5. Notify testers: "New build {{build}} available - please test fixes"
```

### 5.2 Build Cadence

- **Day 1-2**: Initial build, invite testers
- **Day 3**: First feedback wave, P0 fixes
- **Day 4**: Build 2, verify fixes
- **Day 5**: More feedback, P1 fixes
- **Day 6**: Build 3, regression test
- **Day 7**: Final build candidate for External Beta

---

## Phase 6: Exit Criteria for Internal Beta

### ✅ All Must Pass

- [ ] **Zero P0/P1 bugs** remaining
- [ ] **Crash-free rate**: 100% (no crashes in Crashlytics)
- [ ] **All critical flows work**: Inventory → Scan → Recipe → Meal Plan → Shopping
- [ ] **Firebase Functions**: AI Chef & Vision respond < 5s
- [ ] **CloudKit Sync**: Works across 2+ devices
- [ ] **Household**: Create/join/share works end-to-end
- [ ] **Localization**: TR/EN complete, no layout issues
- [ ] **Accessibility**: VoiceOver + Dynamic Type verified
- [ ] **Performance**: Launch < 2s, 60fps scroll, < 150MB memory

### 📊 Metrics to Collect

| Metric | Target | Actual |
|--------|--------|--------|
| Crash-free sessions | 100% | |
| Avg session length | > 5 min | |
| Feature completion rate | > 90% | |
| Tester satisfaction (1-5) | > 4.0 | |
| Build processing time | < 15 min | |

---

## Troubleshooting Common Issues

| Issue | Solution |
|-------|----------|
| `Build processing stuck` | Wait 30 min, then contact Apple Support if > 1 hour |
| `Tester can't install` | Verify device registered, tester accepted invite, iOS version compatible |
| `Crash on launch` | Check Crashlytics for dSYM, verify entitlements, check Firebase init order |
| `Functions return 401` | Verify App Check enforcement not blocking, check Functions deployed |
| `CloudKit sync fails` | Verify iCloud entitlements, check container identifier matches |
| `Dark mode broken` | Check all views use AppColor semantic colors, not hardcoded |

---

## Checklist for Completion

- [ ] Build 1 uploaded to TestFlight
- [ ] 5-10 internal testers added and active
- [ ] Test plan distributed to testers
- [ ] Daily monitoring for 7 days
- [ ] All P0/P1 bugs fixed
- [ ] Zero crashes in Crashlytics
- [ ] All critical flows verified by 2+ testers
- [ ] Final build candidate selected for External Beta
- [ ] Release notes prepared for External Beta

---

## Timeline

| Day | Activity |
|-----|----------|
| 1 | Upload Build 1, invite testers, share test plan |
| 2 | Monitor installs, triage initial feedback |
| 3 | Fix P0, upload Build 2 |
| 4 | Verify Build 2, collect more feedback |
| 5 | Fix P1, upload Build 3 |
| 6 | Regression test Build 3 |
| 7 | **Go/No-Go for External Beta** |

**Total: 7 days (1 week)**

---

## References

- [TestFlight Documentation](https://developer.apple.com/testflight/)
- [App Store Connect Help - TestFlight](https://help.apple.com/app-store-connect/#/devb1cbe3e6d)
- [Fastlane pilot action](https://docs.fastlane.tools/actions/pilot/)
- [TestFlight Best Practices](https://developer.apple.com/app-store/testflight/)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.8)*