---
name: app-store-connect
description: App Store Connect API operations for iOS release management
category: deployment
version: 1.0.0
---

# App Store Connect Skill

Provides programmatic access to App Store Connect via the official API for release automation.

## Capabilities

- **Authentication**: JWT-based API key authentication
- **Build Management**: List builds, check processing status
- **Version Management**: Create/update app versions
- **Metadata Management**: Localized metadata (descriptions, keywords, screenshots)
- **Screenshot Upload**: Upload screenshots for all device sizes
- **App Preview Upload**: Upload App Preview videos
- **TestFlight Internal**: Manage internal testing groups
- **TestFlight External**: Manage external testing groups, beta review
- **Submission**: Submit for App Store review
- **Status Monitoring**: Track review status, release status

## Prerequisites

- App Store Connect API Key (`.p8` file)
- Key ID, Issuer ID
- API Key with **App Manager** role (minimum) or **Admin** (for submission)
- Base64-encoded private key

## Environment Variables (Required)

```bash
APP_STORE_CONNECT_API_KEY      # Base64-encoded .p8 private key
APP_STORE_CONNECT_API_ISSUER   # Issuer ID from App Store Connect
APP_STORE_CONNECT_API_KEY_ID   # Key ID from App Store Connect
```

## API Endpoints Used

| Operation | Endpoint |
|-----------|----------|
| List builds | `GET /v1/apps/{id}/builds` |
| Build status | `GET /v1/builds/{id}` |
| Create version | `POST /v1/apps/{id}/appStoreVersions` |
| Update metadata | `PATCH /v1/appStoreVersions/{id}` |
| Upload screenshot | `POST /v1/appStoreVersions/{id}/appScreenshots` |
| Upload preview | `POST /v1/appStoreVersions/{id}/appPreviews` |
| TestFlight groups | `GET /v1/apps/{id}/betaGroups` |
| Submit for review | `POST /v1/appStoreVersions/{id}/submitForReview` |

## Fastlane Integration

The skill works through Fastlane's `app_store_connect_api_key` and actions:

```ruby
api_key = app_store_connect_api_key(
  key_id: ENV["APP_STORE_CONNECT_API_KEY_ID"],
  issuer_id: ENV["APP_STORE_CONNECT_API_ISSUER"],
  key_content: ENV["APP_STORE_CONNECT_API_KEY"],
  is_key_content_base64: true
)

upload_to_testflight(api_key: api_key, ...)
upload_to_app_store(api_key: api_key, ...)
```

## Screenshot Requirements

| Device | Resolution | Count per Language |
|--------|------------|--------------------|
| iPhone 6.7" | 1290×2796 | 8 |
| iPhone 6.5" | 1242×2688 | 8 |
| iPhone 5.5" | 1242×2208 | 8 |
| iPad Pro 12.9" | 2048×2732 | 8 |

**Total**: 3 devices × 2 languages × 8 screens = 48 screenshots

## App Preview Requirements

| Device | Resolution | Duration | Count |
|--------|------------|----------|-------|
| iPhone 6.7" | 1290×2796 | 15-30s | 2 langs |
| iPhone 6.5" | 1242×2688 | 15-30s | 2 langs |
| iPad Pro 12.9" | 2048×2732 | 15-30s | 2 langs |

**Total**: 6 videos (3 devices × 2 languages)

## Error Handling

| Error | Resolution |
|-------|------------|
| "Invalid API Key" | Verify Key ID, Issuer ID, Base64 key |
| "Permission denied" | Ensure API Key has App Manager/Admin role |
| "Build not processed" | Wait for build processing (5-30 min) |
| "Screenshot rejected" | Check resolution/orientation matches device |
| "Metadata validation failed" | Verify required fields, character limits |

## Manual Approval Gates

- **External Beta Review**: Apple manual review required (cannot bypass)
- **App Store Submission**: Requires explicit human approval before submit
- **API Key Generation**: Must be done manually in App Store Connect
- **First Release Setup**: App record creation in App Store Connect

## Security

- **Never log** API keys or secrets
- **Never commit** `.p8` files to repository
- Use GitHub Secrets for CI/CD
- Rotate keys periodically (max 50 keys allowed)