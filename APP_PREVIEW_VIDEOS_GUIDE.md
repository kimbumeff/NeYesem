// Importers/Callers: App Store Connect, Marketing team, Video editors
// Affected API: App Store Connect App Preview API
// Data Schemas: None
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# App Preview Videos Creation Guide

This document provides specifications and workflow for creating App Store App Preview videos for NeYesem.

## Required Video Specifications

### Technical Requirements (Apple Mandatory)

| Specification | Requirement |
|---------------|-------------|
| **Duration** | 15-30 seconds (max 30s) |
| **Resolution** | Device native resolution (see table below) |
| **Frame Rate** | 30 fps |
| **Codec** | H.264 (High Profile) |
| **Container** | .mov or .mp4 |
| **Bitrate** | 10-12 Mbps (1080p), 15-20 Mbps (4K) |
| **Audio** | Stereo AAC, 44.1 kHz, 256 kbps |
| **Color Space** | Rec. 709 (sRGB) |
| **Orientation** | Portrait (primary), Landscape (if app supports) |

### Device Resolutions Required

| Device | Resolution | Scale | Notes |
|--------|------------|-------|-------|
| **iPhone 6.5"** | 1290 × 2796 | 3x | iPhone 14/15 Pro Max |
| **iPhone 5.5"** | 1242 × 2208 | 3x | iPhone 8 Plus |
| **iPad Pro 12.9"** | 2048 × 2732 | 2x | 6th gen M2 |

### Localization
- **Turkish (Primary)**: Voiceover + captions in Turkish
- **English (Secondary)**: Voiceover + captions in English

**Total videos**: 3 device sizes × 2 locales = **6 videos**

---

## Video Content Structure (30 Seconds)

### Second 0-3: Hook / App Identity
- App icon animation → App name "NeYesem" → Tagline
- TR: "Akıllı Mutfak Asistanınız"
- EN: "Your Smart Kitchen Assistant"
- Background: Subtle animated food illustrations

### Second 3-8: Problem → Solution (Inventory)
- **Problem**: Fridge with expired food, forgotten items
- **Solution**: Scan barcode → Item added with expiry tracking
- Show: Camera scan, auto-fill name/category/expiry
- TR: "Barkod tarayın, otomatik ekleyin, süre takibi"
- EN: "Scan barcode, auto-add, track expiry"

### Second 8-15: AI Chef Magic
- **Problem**: "Ne pişirsem?" - staring at ingredients
- **Solution**: Tap "AI Şef" → Select ingredients → Get recipe
- Show: Quick action buttons, generated recipe with steps
- TR: "Elinizdeki malzemelerden saniyelerde tarif"
- EN: "Recipes from your ingredients in seconds"

### Second 15-22: Meal Planning & Shopping
- **Problem**: Disorganized meals, forgotten groceries
- **Solution**: Weekly calendar drag-drop → Auto shopping list
- Show: Meal plan calendar, recipe picker, shopping list generation
- TR: "Haftalık plan yapın, liste otomatik oluşsun"
- EN: "Plan weekly meals, auto-generate shopping list"

### Second 22-27: Household & Sync
- **Show**: Household invite → Family members see shared list
- **Show**: iCloud sync across devices
- TR: "Ailenizle paylaşın, cihazlarınız senkronize"
- EN: "Share with family, sync across devices"

### Second 27-30: Closing / Call to Action
- App icon + name + "App Store'da Ücretsiz"
- Background: Clean, animated
- TR: "Hemen indirin, mutfağınızı organize edin"
- EN: "Download free, organize your kitchen"

---

## Production Workflow

### Phase 1: Script & Storyboard (2-3 hours)

Create storyboard with:
- Frame-by-frame sketches
- Voiceover script (TR/EN)
- Screen recordings needed per scene
- Timing annotations

**Voiceover Script Template:**

```markdown
## Turkish Voiceover (30 sn)

[0-3s] "NeYesem - Akıllı Mutfak Asistanınız"
[3-8s] "Barkod tarayın. Fotoğraf çekin. Sesli ekleyin. Son kullanma tarihi otomatik takip edilir."
[8-15s] "Elinizdeki malzemeler ne? AI Şef'e sorun. Saniyelerde size özel tarif."
[15-22s] "Haftalık yemek planı yapın. Alışveriş listesi otomatik oluşsun."
[22-27s] "Ailenizle paylaşın. Tüm cihazlarınız senkronize. iCloud ile güvenle."
[27-30s] "NeYesem. App Store'da ücretsiz. Hemen indirin."

## English Voiceover (30s)

[0-3s] "NeYesem - Your Smart Kitchen Assistant"
[3-8s] "Scan barcodes. Snap photos. Speak to add. Expiry dates tracked automatically."
[8-15s] "What's in your fridge? Ask AI Chef. Get personalized recipes in seconds."
[15-22s] "Plan weekly meals. Shopping list builds itself."
[22-27s] "Share with family. Sync across all devices. Secure with iCloud."
[27-30s] "NeYesem. Free on the App Store. Download now."
```

### Phase 2: Screen Recording (3-4 hours)

#### Option A: Simulator + QuickTime (Free)

```bash
# 1. Boot simulator
xcrun simctl boot "iPhone 15 Pro Max"

# 2. Install app
xcrun simctl install booted ./build/NeYesem-Release.ipa

# 3. Record with QuickTime Player
# File → New Movie Recording → Select simulator as camera
# OR use xcrun simctl io
xcrun simctl io booted recordVideo --type=mp4 recording.mp4
```

#### Option B: Device + Screen Recording (Higher Quality)

1. Connect iPhone/iPad to Mac
2. QuickTime Player → File → New Movie Recording
3. Select device as camera/microphone
4. Record app interactions
5. Save as .mov

#### Option C: Xcode Simulator + Automated UI Tests

Create `NeYesemUITests/VideoRecordingTests.swift`:
```swift
// Use XCUIScreenRecord (Xcode 14+)
func recordAppPreview() {
    let recorder = XCUIScreenRecord()
    recorder.start()
    
    // Perform scripted interactions
    app.tabBars.buttons["tab_scan"].tap()
    // ... barcode scan simulation ...
    app.tabBars.buttons["tab_chef"].tap()
    // ... AI chef flow ...
    
    recorder.stop { url, error in
        // Save video
    }
}
```

### Phase 3: Video Editing (4-6 hours)

**Tools**: Final Cut Pro, DaVinci Resolve (free), Premiere Pro, or iMovie

#### Editing Checklist:
- [ ] Trim to exactly 30 seconds (or 15-30s)
- [ ] Add voiceover (record separately for clean audio)
- [ ] Add captions/subtitles (TR/EN) - burned in
- [ ] Add background music (subtle, royalty-free)
- [ ] Color correct to match app UI
- [ ] Add app icon/branding at start/end
- [ ] Export at required specs (H.264, 30fps, correct resolution)

#### Caption Style:
- **Font**: SF Pro Rounded, 24-28pt
- **Color**: White with black outline/shadow
- **Position**: Bottom safe area (80px from bottom)
- **Animation**: Fade in/out (0.3s)
- **Sync**: Perfect lip-sync with voiceover

### Phase 4: Localization (2 hours per locale)

For each locale (TR/EN):
1. Record voiceover with native speaker
2. Translate captions
3. Re-time captions to match voiceover pacing
4. Re-export video

### Phase 5: Export & Validation (1 hour)

```bash
# Validate with ffprobe
ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate,codec_name -of csv=p=0 video.mov

# Should output: 1290,2796,30/1,h264 (for 6.5")
```

---

## Quality Checklist

### Technical ✅
- [ ] Correct resolution per device
- [ ] 30 fps constant frame rate
- [ ] H.264 High Profile codec
- [ ] 10-20 Mbps bitrate
- [ ] Stereo AAC audio, 44.1kHz
- [ ] Duration 15-30 seconds
- [ ] No letterboxing/pillarboxing

### Content ✅
- [ ] Shows actual app functionality (no mockups)
- [ ] Accurate representation of features
- [ ] No "coming soon" or placeholder features
- [ ] Voiceover matches on-screen actions
- [ ] Captions accurate and synced
- [ ] App name/logo visible at start/end

### App Store Guidelines ✅
- [ ] No third-party content without rights
- [ ] No pricing/promotional text in video
- [ ] No "best", "#1", "top rated" claims
- [ ] Complies with Human Interface Guidelines
- [ ] Safe for all ages (4+ rating)

---

## Upload to App Store Connect

### Manual Upload
1. [App Store Connect](https://appstoreconnect.apple.com) → My Apps → NeYesem
2. App Store tab → Version 1.0.0
3. **App Previews** section → Add for each device size
4. Upload .mov/.mp4 file
5. Set **Poster Frame** (thumbnail shown before play)
6. Select **Locale** (Turkish/English)

### Fastlane Delivery
```ruby
# In Fastfile
lane :upload_app_previews do
  deliver(
    app_previews_path: "./app_previews",
    overwrite_app_previews: true,
    skip_metadata: true,
    skip_binary_upload: true,
    skip_screenshots: true,
    submit_for_review: false
  )
end
```

---

## Timeline & Resources

| Phase | Task | Effort | Owner |
|-------|------|--------|-------|
| 1 | Script & Storyboard | 3 hours | PM + Designer |
| 2 | Screen Recording | 4 hours | Developer |
| 3 | Video Editing | 6 hours | Video Editor |
| 4 | Localization (TR+EN) | 4 hours | Native Speakers |
| 5 | Export & Validation | 1 hour | Developer |
| 6 | Upload & QA | 1 hour | PM |
| **Total** | | **~19 hours** | |

### Required Assets
- [ ] App icon animation (from Assets.xcassets)
- [ ] Food illustrations (cartoon style)
- [ ] Background music (royalty-free, ~30s loop)
- [ ] Voiceover recording (native TR/EN speakers)
- [ ] Brand colors (from Theme.swift)
- [ ] Test devices with realistic data

---

## Cost Estimate (If Outsourcing)

| Resource | Estimate |
|----------|----------|
| Video Editor (freelance) | $300-500 |
| Voiceover TR (native) | $50-100 |
| Voiceover EN (native) | $50-100 |
| Music License | $20-50 |
| **Total** | **$420-750** |

---

## References

- [App Preview Specifications](https://developer.apple.com/app-store/marketing/guidelines/#app-previews)
- [App Store Connect Help - App Previews](https://help.apple.com/app-store-connect/#/devc3f6425d)
- [Human Interface Guidelines - App Previews](https://developer.apple.com/design/human-interface-guidelines/ios/app-architecture/app-previews/)
- [ffmpeg for validation](https://ffmpeg.org/)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.7)*