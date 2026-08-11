// Importers/Callers: App Store Connect, Marketing team, Designers
// Affected API: App Store Connect Screenshots API
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# App Store Screenshots Creation Guide

This document provides specifications and workflow for creating App Store screenshots for NeYesem.

## Required Screenshot Specifications

### Device Sizes (Required)

| Device | Size | Dimensions (px) | Scale Factor | Notes |
|--------|------|------------------|--------------|-------|
| **iPhone 6.5"** | iPhone 14 Pro Max / 15 Pro Max | 1290 × 2796 | 3x | Primary marketing size |
| **iPhone 5.5"** | iPhone 8 Plus | 1242 × 2208 | 3x | Legacy but required |
| **iPad Pro 12.9"** | 6th gen (M2) | 2048 × 2732 | 2x | Required for iPad support |

### Localization
- **Turkish (Primary)**: All screenshots in Turkish
- **English (Secondary)**: All screenshots in English

### Screenshot Count per Locale
- **Minimum**: 5 screenshots per device size
- **Maximum**: 10 screenshots per device size
- **Recommended**: 8 screenshots per device size per locale

**Total needed**: 3 device sizes × 2 locales × 8 screenshots = **48 screenshots**

---

## Screen Content Plan

### Screenshot 1: Home Dashboard (Ana Sayfa)
- **Shows**: Inventory summary, quick actions, recent items
- **Key UI**: 7-tab bar, inventory cards, quick action buttons
- **TR**: "NeYesem - Akıllı Mutfak Asistanınız"
- **EN**: "NeYesem - Your Smart Kitchen Assistant"

### Screenshot 2: Inventory Management (Envanter)
- **Shows**: Full inventory list with search, filter, add item
- **Key UI**: Search bar, storage filter (Pantry/Fridge/Freezer), item rows with expiry badges
- **TR**: "Envanter Yönetimi - Barkod, Fotoğraf, Sesli Ekleme"
- **EN**: "Inventory Management - Barcode, Photo, Voice Entry"

### Screenshot 3: Scan & Add Item (Tarama ve Ekleme)
- **Shows**: Camera view, barcode scanner, photo recognition, voice input
- **Key UI**: ScanView with camera overlay, barcode frame, voice button
- **TR**: "Hızlı Ekleme - Barkod, AI Vision, Sesli Komut"
- **EN**: "Quick Add - Barcode, AI Vision, Voice Command"

### Screenshot 4: AI Chef Recipe Generation (AI Şef)
- **Shows**: AI Chef view with quick actions, custom query, generated recipe
- **Key UI**: Quick action buttons (Hızlı, Düşük Kalori, Vejetaryen), recipe result with ingredients/steps
- **TR**: "AI Şef - Elinizdeki Malzemelerden Tarif"
- **EN**: "AI Chef - Recipes from Your Ingredients"

### Screenshot 5: Recipe Detail (Tarif Detayı)
- **Shows**: Full recipe with ingredients, steps, nutrition, dietary tags
- **Key UI**: Hero image, ingredient list with quantities, step-by-step instructions, diet badges
- **TR**: "Detaylı Tarifler - Malzemeler, Adımlar, Besin Değerleri"
- **EN**: "Detailed Recipes - Ingredients, Steps, Nutrition"

### Screenshot 6: Meal Planning Calendar (Yemek Planı)
- **Shows**: Weekly calendar view with meal slots, recipe picker
- **Key UI**: Week navigation, day cards, meal type slots (Kahvaltı/Öğle/Akşam/Ara), add meal button
- **TR**: "Haftalık Yemek Planı - Takvim Görünümü"
- **EN**: "Weekly Meal Plan - Calendar View"

### Screenshot 7: Shopping List (Alışveriş Listesi)
- **Shows**: Shopping list with categories, checkboxes, price tracking, share
- **Key UI**: Item rows with toggle, category grouping, sort menu, share button
- **TR**: "Akıllı Alışveriş Listesi - Fiyat Takibi, Paylaşım"
- **EN**: "Smart Shopping List - Price Tracking, Sharing"

### Screenshot 8: Settings & Household (Ayarlar ve Hane Paylaşımı)
- **Shows**: Settings with iCloud sync, household management, language, dark mode
- **Key UI**: Household create/join, invite code, member roles, backup options
- **TR**: "Ayarlar - iCloud, Hane Paylaşımı, Koyu Mod"
- **EN**: "Settings - iCloud, Household Sharing, Dark Mode"

---

## Creation Workflow

### Option 1: Xcode Simulator (Free, Built-in)

```bash
# 1. Build and run app on each simulator
# 2. Navigate to each screen
# 3. Press Cmd+S (Save Screenshot) in Simulator
# 4. Screenshots saved to Desktop

# Automated approach with xcrun:
xcrun simctl boot "iPhone 15 Pro Max"
xcrun simctl install booted ./build/NeYesem.app
xcrun simctl launch booted com.neyesem.neyesem
# ... navigate to screen ...
xcrun simctl io booted screenshot screenshot_65_home.png
```

### Option 2: Fastlane Snapshot (Automated)

Create `fastlane/Snapfile`:
```ruby
# fastlane/Snapfile
devices([
  "iPhone 15 Pro Max",      # 6.5"
  "iPhone 8 Plus",          # 5.5"
  "iPad Pro (12.9-inch) (6th generation)"  # 12.9"
])

languages([
  "tr-TR",
  "en-US"
])

scheme("NeYesem")

output_directory("./screenshots")

clear_previous_screenshots(true)

concurrent_simulators(false)

stop_after_first_error(true)

# Custom setup
setup_for_device_change do |device, locale|
  # Reset app state, seed test data
  system("xcrun simctl erase all")
end
```

Create `fastlane/SnapshotHelper.swift`:
```swift
// fastlane/SnapshotHelper.swift
import XCTest

func snapshot(_ name: String, waitForLoadingIndicator: Bool = true) {
  // Implementation from fastlane snapshot
}
```

Create `NeYesemUITests/SnapshotTests.swift`:
```swift
// NeYesemUITests/SnapshotTests.swift
import XCTest

class SnapshotTests: XCTestCase {
    let app = XCUIApplication()
    
    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-UITest_Snapshot", "-AppleLanguages", "(tr)"]
        app.launch()
    }
    
    func testHomeScreen_TR() {
        // Navigate and verify home screen
        snapshot("01_Home_TR")
    }
    
    func testInventoryScreen_TR() {
        app.tabBars.buttons["tab_inventory"].tap()
        snapshot("02_Inventory_TR")
    }
    
    // ... repeat for all screens and English locale
}
```

Run:
```bash
cd fastlane
bundle exec fastlane snapshot
```

### Option 3: Figma/Design Tool (For Polished Marketing)

1. Import app screenshots as base
2. Add device frames (Apple provides official frames)
3. Add marketing copy/overlays
4. Ensure consistent styling across all screens
5. Export at required dimensions

---

## Figma Template Setup

### Apple Device Frames (Official)
- Download from: https://developer.apple.com/design/resources/
- Use "App Store Screenshots" templates

### Frame Dimensions for Export
| Device | Portrait Export Size |
|--------|---------------------|
| iPhone 6.5" | 1290 × 2796 |
| iPhone 5.5" | 1242 × 2208 |
| iPad Pro 12.9" | 2048 × 2732 |

### Marketing Overlay Guidelines
- **Safe Area**: Keep text 80px from edges
- **Font**: SF Pro Display / Rounded
- **Headline**: 48-56pt, Bold
- **Subheadline**: 28-32pt, Medium
- **Colors**: Use NeYesem brand colors (AppColor.primary, etc.)

---

## Quality Checklist

### Technical Requirements ✅
- [ ] Correct dimensions (no scaling artifacts)
- [ ] No status bar (or clean status bar)
- [ ] No simulator chrome (carousel indicators, etc.)
- [ ] PNG format, 72 DPI
- [ ] sRGB color profile
- [ ] No transparency (opaque background)

### Content Requirements ✅
- [ ] All UI text in correct language (TR/EN)
- [ ] Realistic sample data (not "Test Item 1")
- [ ] Show key features clearly
- [ ] Demonstrate app value proposition
- [ ] Consistent visual style across all 48 screenshots

### App Store Guidelines ✅
- [ ] No "beta", "preview", version numbers
- [ ] No placeholder text
- [ ] Accurate representation of app functionality
- [ ] No third-party branding without permission
- [ ] Comply with App Store Marketing Guidelines

---

## Upload to App Store Connect

### Manual Upload
1. Go to [App Store Connect](https://appstoreconnect.apple.com)
2. Select **My Apps** → **NeYesem**
3. Go to **App Store** tab → **Version** (1.0.0)
4. Scroll to **Screenshots** section
5. Drag and drop for each device size and locale

### Fastlane Delivery (Automated)
```ruby
# In Fastfile
lane :upload_screenshots do
  deliver(
    screenshots_path: "./screenshots",
    overwrite_screenshots: true,
    skip_metadata: true,
    skip_binary_upload: true,
    submit_for_review: false
  )
end
```

Run:
```bash
bundle exec fastlane upload_screenshots
```

---

## Timeline & Resources

| Task | Effort | Owner |
|------|--------|-------|
| Seed test data in app | 2 hours | Developer |
| Capture screenshots (simulator) | 4 hours | Developer |
| Polish in Figma (frames, copy) | 6 hours | Designer |
| Review & QA (both locales) | 2 hours | PM + QA |
| Upload to App Store Connect | 1 hour | Developer |
| **Total** | **~15 hours** | |

### Required Assets
- [ ] App icon (all sizes from Assets.xcassets)
- [ ] Brand color codes (from Theme.swift)
- [ ] Marketing copy (from AppStoreMetadata.md)
- [ ] Device frames (Apple Design Resources)
- [ ] Test data script (to populate realistic content)

---

## Test Data for Screenshots

Create realistic sample data:
```swift
// Sample data for screenshots
let sampleInventory = [
    InventoryItem(displayName: "Süt", quantity: 1, unit: "L", category: "sut", expiryDate: Date().addingTimeInterval(86400*3)),
    InventoryItem(displayName: "Yumurta", quantity: 10, unit: "adet", category: "protein", expiryDate: Date().addingTimeInterval(86400*7)),
    InventoryItem(displayName: "Domates", quantity: 5, unit: "adet", category: "sebze", expiryDate: Date().addingTimeInterval(86400*5)),
    // ... more items
]
```

---

## References

- [App Store Screenshot Specifications](https://developer.apple.com/app-store/marketing/guidelines/)
- [App Store Connect Help - Screenshots](https://help.apple.com/app-store-connect/#/devedc6e8e8a)
- [fastlane snapshot](https://docs.fastlane.tools/actions/snapshot/)
- [Apple Design Resources](https://developer.apple.com/design/resources/)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.6)*