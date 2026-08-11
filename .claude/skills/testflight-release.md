---
name: testflight-release
description: TestFlight internal and external beta management for iOS release
category: release
version: 1.0.0
---

# TestFlight Release Skill

Manages TestFlight internal and external beta testing for the NeYesem iOS app.

## Capabilities

- **Internal Testing**: Manage internal tester groups
- **External Testing**: Manage external tester groups
- **Build Assignment**: Assign builds to testing groups
- **Beta Review**: Submit for Beta App Review
- **Status Monitoring**: Track testing status and feedback

## Prerequisites

- App Store Connect API Key with App Manager/Admin role
- Fastlane configured with API key
- Build uploaded and processed in App Store Connect
- TestFlight enabled in App Store Connect

## Internal Testing

### Groups
- Default: "Internal Testers" (App Store Connect users with access)
- Max: 100 testers per group
- Automatic access: All App Store Connect users with Admin/App Manager/Developer roles

### Commands
```bash
# Via Fastlane
fastlane ios beta  # Uses beta lane in Fastfile

# Manual via API
# GET /v1/apps/{id}/betaGroups
# POST /v1/betaGroups/{id}/builds
```

### Validation
- Build assigned to internal group
- Internal testers can install via TestFlight app
- Feedback collection via TestFlight

## External Testing

### Groups
- Custom groups (e.g., "External Beta Testers", "VIP Users")
- Max: 10,000 testers per app
- Requires Beta App Review approval

### Beta App Review Process
1. **Submit build for review** - Via API or App Store Connect UI
2. **Apple review** - 1-2 business days (cannot bypass)
3. **Approval** - External testing enabled
4. **Invite testers** - Email or public link

### Commands
```bash
# Submit for Beta App Review (via Fastlane)
# Requires: beta_app_review_information in deliver

# Assign build to external group
# POST /v1/betaGroups/{id}/builds

# Invite testers
# POST /v1/betaTesters
```

### Validation
- Beta App Review status: `WAITING_FOR_REVIEW`, `IN_REVIEW`, `APPROVED`, `REJECTED`
- External testers receive invitation email
- Testers can install via TestFlight app

## Build Processing

| Status | Meaning | Action |
|--------|---------|--------|
| `PROCESSING` | Build uploaded, processing | Wait 5-30 min |
| `VALID` | Ready for testing | Assign to groups |
| `INVALID` | Build issues | Check email/logs |
| `EXPIRED` | 90 days passed | Upload new build |

## Fastlane Integration

```ruby
# Fastfile beta lane
lane :beta do
  build_release
  api_key = app_store_connect_api_key(...)
  upload_to_testflight(
    api_key: api_key,
    groups: ["Internal Testers"],
    distribute_external: false,
    changelog: ENV["CHANGELOG"]
  )
end
```

## Error Handling

| Error | Resolution |
|-------|------------|
| "Build not processed" | Wait for processing to complete |
| "Beta review rejected" | Address Apple feedback, resubmit |
| "Group not found" | Create group in App Store Connect first |
| "Tester limit exceeded" | Remove inactive testers or request limit increase |

## Manual Approval Gates

- **Beta App Review**: Apple manual review (CANNOT bypass)
- **External group creation**: Manual in App Store Connect UI
- **First external submit**: Requires explicit approval

## Integration

- **App Store Connect Skill**: Uses same API key
- **Fastlane**: `upload_to_testflight` action
- **GitHub Actions**: `deploy-testflight` job
- **Release Agent**: PHASE 13 (Internal), PHASE 14-15 (External)

## Status Reporting

Agent must report:
- `INTERNAL_READY` - Internal testing configured
- `EXTERNAL_SUBMITTED` - Submitted for Beta App Review
- `WAITING_FOR_APPLE_REVIEW` - Apple review in progress
- `EXTERNAL_APPROVED` - External testing active
- `REJECTED` - Review rejected with reasons
