# NeYesem iOS App - TESTFLIGHT GUIDE

**Version:** 1.0.0  
**Date:** 2026-08-06

---

## OVERVIEW

TestFlight has two phases:
1. **Internal Testing** - 100 team members, immediate
2. **External Testing** - 10,000 testers, Apple review required

---

## PHASE 1: INTERNAL TESTING (7 DAYS)

### Prerequisites
- [ ] App Store Connect app record created
- [ ] Bundle ID: com.neyesem.NeYesem
- [ ] Archive validated and uploaded

### Upload Build
```bash
# Fastlane
fastlane beta

# Or Xcode: Product > Archive > Distribute > TestFlight
```

### Configure Internal Test
1. App Store Connect > TestFlight > Internal Testing
2. Add build, add testers (up to 100)
3. Start testing immediately

### 7-Day Test Plan

| Day | Focus |
|-----|-------|
| 1 | Launch, onboarding |
| 2 | Inventory + barcode scan |
| 3 | Shopping list + toggle/edit |
| 4 | Recipes browser + filters |
| 5 | AI Chef generation |
| 6 | Meal plan + household |
| 7 | Settings + backup/restore |

### Exit Criteria
- [ ] Crash-free > 99.9%
- [ ] All core flows work
- [ ] No data loss
- [ ] Performance acceptable

---

## PHASE 2: EXTERNAL TESTING (2-4 WEEKS)

### Test Groups
| Group | Size | Focus |
|-------|------|-------|
| Power Users | 20-30 | All features |
| Family Households | 15-20 | Sharing, meal planning |
| Dietary Restricted | 15-20 | AI Chef diets |
| General Users | 30-50 | Core flows |
| Accessibility | 5-10 | VoiceOver, Dynamic Type |

### Submit for Review
1. Add build to External Testing
2. Select groups
3. Add test information
4. Submit (24-48h Apple review)

### Exit Criteria
- [ ] Crash-free > 99.5%
- [ ] No critical bugs
- [ ] All groups tested core flows
- [ ] Accessibility passed
- [ ] Performance: Launch < 3s, 60fps scroll

---

## BUILD MANAGEMENT

### Versioning
```
1.0.0 Build 1 (Internal) -> 2 (Fix) -> 3 (External) -> 4 (Fix) -> 5 (RC)
```

### Fastlane Automation
```ruby
lane :beta do
  build_app(scheme: "NeYesem", export_method: "app-store")
  upload_to_testflight(groups: ["Internal Testers"])
end

lane :beta_external do
  build_app(scheme: "NeYesem", export_method: "app-store")
  upload_to_testflight(groups: ["External Testers"], distribute_external: true)
end
```

---

## FEEDBACK TEMPLATE

```
Device: iPhone [model], iOS [version]
Build: [number]

Testing: [ ] Inventory [ ] Recipes [ ] AI Chef [ ] Meal Plan [ ] Shopping [ ] Household [ ] Settings [ ] Scan

Issue: [Steps to reproduce]
Expected: [What should happen]
Actual: [What happened]
Severity: Critical / High / Medium / Low
```

---

## COMMON ISSUES

| Issue | Solution |
|-------|----------|
| Build not appearing | Wait 10-30 min, check Activity tab |
| Can't install | Verify UDID (internal) or group approval (external) |
| Crash on launch | Check Crashlytics, verify GoogleService-Info.plist |
| External review rejected | Add detailed "What to Test" notes |

---

*Generated: 2026-08-06*  
*NeYesem v1.0.0 TestFlight Guide*