// Importers/Callers: App Store Connect, External TestFlight testers, Marketing team
// Affected API: App Store Connect TestFlight External API, Fastlane pilot
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# TestFlight External Beta Guide

This document provides step-by-step instructions for running a TestFlight External Beta for NeYesem.

## Prerequisites

- ✅ Internal Beta completed successfully (Task 1.8)
- ✅ Zero P0/P1 bugs remaining
- ✅ Crash-free rate 100% in Internal Beta
- ✅ All critical flows verified
- ✅ App Store Connect version 1.0.0 ready with metadata
- ✅ Screenshots and App Previews uploaded
- ✅ Privacy Policy URL accessible
- ✅ Export Compliance completed (App Store Connect)

---

## Phase 1: Prepare for External Testing

### 1.1 Select Final Build

From Internal Beta, select the build that:
- [ ] Passed all exit criteria
- [ ] Has been tested by 3+ internal testers
- [ ] No regressions in last 2 builds
- [ ] Build number recorded: **Build {{BUILD_NUMBER}}**

### 1.2 Create External Test Groups

In App Store Connect → TestFlight → **External Testing**:

| Group Name | Size | Focus | Recruitment |
|------------|------|-------|-------------|
| **Core Users** | 20-30 | All features, daily use | Team network, social media |
| **Power Users** | 10-15 | Advanced features, edge cases | Cooking communities, tech forums |
| **Localization QA** | 5-10 | TR/EN, RTL preview, date formats | Native speakers |
| **Accessibility** | 3-5 | VoiceOver, Dynamic Type, Switch Control | Accessibility advocates |
| **Device Diversity** | 10-15 | Older devices, iPad, SE models | Device lab, TestFlight public link |

**Total Target: 50-70 external testers** (max 10,000 allowed)

### 1.3 Configure Test Groups

For each group in App Store Connect:
1. Click **Test Groups** → **+**
2. Name group
3. Add **App Store Connect Users** or **Public Link**
4. Set **Test Criteria** (What to Test) per group
5. Enable **Automatic Distribution** for new builds

---

## Phase 2: Recruit External Testers

### 2.1 Recruitment Channels

| Channel | Method | Expected Signups |
|---------|--------|------------------|
| **Team Network** | Direct email/slack to contacts | 15-20 |
| **Twitter/X** | Post with TestFlight public link | 10-15 |
| **Reddit** | r/TestFlight, r/iOSProgramming, cooking subs | 10-15 |
| **Discord** | iOS dev servers, cooking communities | 5-10 |
| **Email List** | If newsletter exists | 5-10 |
| **Public Link** | Share(TestFlight) → Public Link | Unlimited |

### 2.2 Public Link Setup

1. App Store Connect → TestFlight → **External Testing**
2. Select group → **Enable Public Link**
3. Copy link: `https://testflight.apple.com/join/{{CODE}}`
4. Share with custom message

### 2.3 Tester Onboarding Email Template

```markdown
Subject: 🍳 NeYesem External Beta Invitation - Test Our Smart Kitchen App!

Hi {{name}},

Thanks for signing up to test NeYesem! Here's what you need to know:

## 📱 How to Join
1. Install **TestFlight** from App Store (if not already)
2. Click your unique link: {{TESTFLIGHT_LINK}}
3. Tap "Accept" → "Install" → Open NeYesem

## 🎯 What We Need You to Test
**Focus Area:** {{GROUP_FOCUS}}

### Critical Flows (Must Test):
- [ ] Add 5+ items to inventory (barcode, photo, voice, manual)
- [ ] Scan a real product barcode
- [ ] Generate 3 recipes with AI Chef
- [ ] Create a weekly meal plan
- [ ] Generate shopping list from meal plan
- [ ] Share shopping list with someone

### Report Issues:
- **In TestFlight**: Shake device → "Send Beta Feedback"
- **Email**: beta@neyesem.app (with device/iOS version)
- **Screenshots**: Always attach!

## ⏱ Time Commitment
- **Minimum**: 30 minutes over 2 weeks
- **Ideal**: Use as your daily kitchen app

## 🎁 Thank You!
- Early access to NeYesem
- Your name in credits (optional)
- Lifetime free Pro features (when launched)

Questions? Reply to this email.

The NeYesem Team
```

---

## Phase 3: Manage External Beta (2-4 Weeks)

### 3.1 Build Distribution Strategy

| Week | Build | Purpose |
|------|-------|---------|
| 1 | Build {{N}} | Initial external release |
| 2 | Build {{N+1}} | Fix P0/P1 from Week 1 feedback |
| 3 | Build {{N+2}} | Fix P2, localization polish |
| 4 | Build {{N+3}} | **Release Candidate** - Final polish |

### 3.2 Daily Monitoring Dashboard

Track in App Store Connect → TestFlight → **External Testing**:

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Active testers | > 60% of invited | < 40% by Day 3 |
| Sessions/tester/week | > 3 | < 1 by Day 7 |
| Crash-free rate | 100% | Any crash = P0 |
| Feedback items/week | > 20 | < 5 by Day 5 |
| Avg session length | > 5 min | < 2 min |

### 3.3 Feedback Triage (Daily)

**Morning (9:00)**: Review overnight feedback
- Categorize: P0/P1/P2/P3
- Assign to developer
- Respond to tester in TestFlight

**Evening (18:00)**: Check build status
- Processing complete?
- New crashes in Crashlytics?
- Tester engagement?

### 3.4 Communication Cadence

| Day | Action |
|-----|--------|
| 1 | Send welcome email with test guide |
| 3 | Check-in: "How's testing going? Any blockers?" |
| 7 | Mid-beta survey (Google Form) |
| 10 | "New build available - please update" |
| 14 | Final push: "Last week for feedback!" |
| 21 | **Beta ends** - Thank you email, credits |

---

## Phase 4: External Beta Exit Criteria

### ✅ Mandatory (All Must Pass)

- [ ] **Crash-free rate**: 100% (Crashlytics + Xcode Organizer)
- [ ] **Active testers**: > 30 testers with ≥ 2 sessions
- [ ] **Critical flows**: 100% pass rate by 3+ testers each
- [ ] **P0/P1 bugs**: Zero remaining
- [ ] **P2 bugs**: < 5 remaining (documented for v1.0.1)
- [ ] **Localization**: TR/EN verified by native speakers
- [ ] **Accessibility**: VoiceOver + Dynamic Type tested
- [ ] **Performance**: Launch < 2s, 60fps, < 150MB RAM
- [ ] **Battery**: No excessive drain reports
- [ ] **App Store Guidelines**: No violations flagged

### 📊 Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Feature completion rate | > 90% | Tester survey |
| Net Promoter Score | > 40 | Post-beta survey |
| "Would recommend" | > 80% | Post-beta survey |
| Critical bugs found | 0 | Crashlytics + feedback |
| Store readiness score | 100% | Internal checklist |

---

## Phase 5: Transition to App Store Submission

### 5.1 Final Build Preparation

```bash
# 1. Ensure all fixes committed
git status  # Should be clean

# 2. Final version bump if needed
# Usually keep same version, increment build
cd fastlane
bundle exec fastlane increment_build

# 3. Tag release candidate
git tag -a "v1.0.0-rc.{{BUILD}}" -m "Release Candidate for App Store"
git push origin --tags

# 4. CI/CD builds and uploads to TestFlight (External)
# 5. Wait for "Ready to Test" → Promote to App Store
```

### 5.2 Promote to App Store

In App Store Connect → TestFlight → **Builds**:
1. Find final RC build
2. Click **App Store** button (not "Export Compliance")
3. Select **Submit for Review**

---

## Phase 6: Post-Beta Cleanup

### 6.1 Tester Appreciation

```markdown
Subject: 🎉 NeYesem Beta Complete - Thank You!

Hi {{name}},

NeYesem External Beta is now complete. Thank you for your invaluable feedback!

**Your Impact:**
- {{X}} crashes prevented
- {{Y}} UI improvements made
- {{Z}} localization fixes applied

**What's Next:**
- App Store submission this week
- Expected launch: {{DATE}}
- You'll get early access notification

**Your Reward:**
- Lifetime free Pro features
- Name in App Store credits (opt-in: reply YES)

Stay tuned!

The NeYesem Team
```

### 6.2 Archive Feedback

Export all TestFlight feedback:
1. App Store Connect → TestFlight → **Feedback**
2. Filter by build → Export CSV
3. Save to `docs/beta-feedback-external-{{DATE}}.csv`
4. Link in GitHub release notes

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| `Public link not working` | Verify group has "Public Link" enabled, link not expired (90 days) |
| `Tester can't see build` | Check build status "Ready to Test", group has build added |
| `Low tester engagement` | Send reminder, simplify test guide, offer incentive |
| `Too many P2 bugs` | Prioritize top 10, defer rest to v1.0.1 |
| `App Review rejects` | Address rejection reasons, resubmit (usually 24h) |

---

## Checklist for Completion

- [ ] External test groups created (4-5 groups)
- [ ] 50+ external testers recruited
- [ ] Test guide distributed
- [ ] Daily monitoring for 14-28 days
- [ ] Weekly builds with fixes
- [ ] All exit criteria met
- [ ] Final RC build promoted to App Store
- [ ] Thank you emails sent
- [ ] Feedback archived

---

## Timeline

| Week | Activity |
|------|----------|
| 1 | Recruit testers, distribute Build 1, onboarding |
| 2 | Monitor, triage, Build 2 with P0/P1 fixes |
| 3 | Build 3 with P2 fixes, localization polish |
| 4 | **Release Candidate Build**, final verification |
| 4-5 | Promote to App Store, submit for review |

**Total: 2-4 weeks (14-28 days)**

---

## References

- [TestFlight External Testing](https://developer.apple.com/testflight/external-testing/)
- [App Store Connect - Manage Testers](https://help.apple.com/app-store-connect/#/devf7f3f8b5)
- [TestFlight Public Links](https://help.apple.com/app-store-connect/#/devc3b3b4c2)
- [Beta Testing Best Practices](https://developer.apple.com/app-store/testflight/best-practices/)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.9)*