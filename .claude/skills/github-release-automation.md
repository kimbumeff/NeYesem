---
name: github-release-automation
description: GitHub Actions workflow and secrets management for iOS release
category: deployment
version: 1.0.0
---

# GitHub Release Automation Skill

Manages GitHub Actions workflows and secrets for the NeYesem iOS release pipeline.

## Capabilities

- **Workflow Validation**: Verify CI/CD workflow syntax and configuration
- **Secrets Management**: Check required secrets existence
- **Workflow Triggering**: Manual or automatic workflow dispatch
- **Run Monitoring**: Track workflow execution status
- **Artifact Management**: Download build artifacts (IPA)

## Prerequisites

- GitHub CLI (`gh`) installed and authenticated
- Repository access with Actions permissions
- Required secrets configured in repository settings

## Required Secrets

| Secret | Purpose | Source |
|--------|---------|--------|
| `APP_STORE_CONNECT_API_KEY` | Base64 .p8 private key | App Store Connect > Keys |
| `APP_STORE_CONNECT_API_ISSUER` | Issuer ID | App Store Connect > Keys |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID | App Store Connect > Keys |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Base64 Firebase service account | Firebase Console > Service Accounts |
| `FIREBASE_APP_ID` | Firebase iOS App ID | Firebase Console > Project Settings |

## Workflow Files

- `.github/workflows/ci-cd.yml` - Main CI/CD pipeline

## Validation Commands

### Check Secrets Exist
```bash
gh secret list --repo=<owner>/<repo>
```

### Validate Workflow Syntax
```bash
gh workflow view ci-cd --repo=<owner>/<repo>
```

### Trigger Workflow Manually
```bash
gh workflow run ci-cd --repo=<owner>/<repo> -f branch=main
```

### Monitor Workflow Run
```bash
gh run list --repo=<owner>/<repo> --workflow=ci-cd --limit=5
gh run watch <run-id> --repo=<owner>/<repo>
```

### Download Artifacts
```bash
gh run download <run-id> --repo=<owner>/<repo> --name=NeYesem.ipa
```

## Error Handling

| Error | Resolution |
|-------|------------|
| "Secret not found" | Add missing secret in GitHub Settings > Secrets |
| "Workflow not found" | Check `.github/workflows/ci-cd.yml` exists |
| "Permission denied" | Verify `gh auth status` and repo permissions |
| "Build failed" | Check workflow logs for xcodebuild/fastlane errors |

## Integration Points

- **Firebase Release Skill**: Uses `FIREBASE_SERVICE_ACCOUNT_JSON`
- **App Store Connect Skill**: Uses `APP_STORE_CONNECT_*` secrets
- **Fastlane**: Reads secrets as environment variables
- **Release Agent**: Orchestrates workflow triggers

## Manual Approval Gates

- **Secret Creation**: Must be done manually in GitHub UI (cannot automate)
- **First Workflow Run**: Manual trigger recommended for verification
- **Production Deploy**: Workflow only runs on `main` branch push or release creation

## Security

- **Never log** secret values
- **Never commit** secrets to repository
- Use `gh secret set` for updates (values hidden)
- Rotate secrets periodically
