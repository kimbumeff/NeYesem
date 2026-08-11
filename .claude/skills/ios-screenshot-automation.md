---
name: ios-screenshot-automation
description: Automated iOS screenshot generation for App Store Connect
category: release
version: 1.0.0
---

# iOS Screenshot Automation Skill

Automates screenshot capture for App Store Connect using Xcode Simulator and Fastlane snapshot.

## Capabilities

- **Simulator Management**: Create/boot/configure simulators
- **App Installation**: Build and install app on simulators
- **UI Navigation**: Automated navigation to target screens
- **Screenshot Capture**: High-resolution screenshots per device/language
- **Localization**: Switch system language per capture
- **Device Matrix**: Support for all required device sizes
- **Output Organization**: Structured folder output for Fastlane/App Store Connect

## Prerequisites

- macOS with Xcode installed
- Xcode Command Line Tools
- Fastlane installed (`gem install fastlane`)
- `SnapshotHelper.swift` in test target
- App built for simulator (`xcodebuild -configuration Debug -sdk iphonesimulator`)

## Device Matrix (Required)

| Device | Simulator Name | Resolution | Orientation |
|--------|----------------|------------|-------------|
| iPhone 6.7" | iPhone 16 Pro Max | 1290×2796 | Portrait |
| iPhone 6.5" | iPhone 16 Plus | 1242×2688 | Portrait |
| iPhone 5.5" | iPhone 8 Plus | 1242×2208 | Portrait |
| iPad Pro 12.9" | iPad Pro (12.9-inch) (6th gen) | 2048×2732 | Portrait |

## Languages

- Turkish (`tr`)
- English (`en`)

## Target Screens (8 per language)

1. **Home** - Ana ekran / Home screen
2. **Inventory** - Envanter listesi / Inventory list
3. **Add Item** - Ürün ekleme / Add item
4. **Scan** - Barkod/fotoğraf tarama / Scan
5. **Recipes** - Tarif listesi / Recipes list
6. **Recipe Detail** - Tarif detayı / Recipe detail
7. **AI Chef** - AI Şef ekranı / AI Chef screen
8. **Settings** - Ayarlar / Settings

**Total**: 4 devices × 2 languages × 8 screens = 64 screenshots (including iPad)

## Fastlane Snapshot Configuration

### Snapfile
```ruby
devices([
  "iPhone 16 Pro Max",
  "iPhone 16 Plus",
  "iPhone 8 Plus",
  "iPad Pro (12.9-inch) (6th generation)"
])

languages(["tr", "en"])

scheme("NeYesem")
project("NeYesem.xcodeproj")

output_directory("./fastlane/screenshots")
clear_previous_screenshots(true)
reinstall_app(true)
erase_simulator(true)
```

### SnapshotHelper.swift (in UITests)
```swift
func snapshot(_ name: String, waitForLoadingIndicator: Bool = true) {
  let screenshot = XCUIScreen.main.screenshot()
  let attachment = XCTAttachment(screenshot: screenshot)
  attachment.name = name
  attachment.lifetime = .keepAlways
  add(attachment)
}
```

## UITest Implementation

```swift
func testScreenshots() {
  let app = XCUIApplication()
  app.launchArguments = ["-UITest_ScreenshotMode", "YES"]
  app.launch()

  // 1. Home
  snapshot("01_Home_tr")

  // Navigate through tabs
  app.tabBars.buttons["Envanter"].tap()
  snapshot("02_Inventory_tr")

  app.buttons["button_add_item"].tap()
  snapshot("03_AddItem_tr")

  app.tabBars.buttons["Tara"].tap()
  snapshot("04_Scan_tr")

  app.tabBars.buttons["Tarifler"].tap()
  snapshot("05_Recipes_tr")

  // Select first recipe
  app.collectionViews.cells.firstMatch.tap()
  snapshot("06_RecipeDetail_tr")

  app.tabBars.buttons["AI Şef"].tap()
  snapshot("07_AIChef_tr")

  app.tabBars.buttons["Ayarlar"].tap()
  snapshot("08_Settings_tr")
}
```

## Execution

```bash
# Local
cd fastlane
bundle exec fastlane snapshot

# CI/CD (GitHub Actions macOS runner)
# Runs on macos-latest with xcodebuild
```

## Output Structure

```
fastlane/screenshots/
├── tr/
│   ├── iPhone 16 Pro Max/
│   │   ├── 01_Home.png
│   │   └── ...
│   ├── iPhone 16 Plus/
│   └── iPad Pro (12.9-inch)...
└── en/
    └── ...
```

## Validation

- All 64 screenshots exist
- Correct resolution per device
- Correct language (UI text verification)
- No status bar artifacts (clean screenshots)
- Proper naming convention

## Limitations / Manual Steps

- **Requires macOS** - Cannot run on Windows/Linux
- **Simulator only** - No physical device automation in CI
- **Initial setup** - Snapfile, SnapshotHelper, UITests must exist
- **App state** - Must handle login/onboarding state for clean screenshots
- **Dynamic content** - May need mock data for consistent screenshots

## Integration

- **Fastlane**: `deliver` action uploads screenshots to App Store Connect
- **GitHub Actions**: macOS runner job for automated capture
- **Release Agent**: Called during PHASE 10 of master release command