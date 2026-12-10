# Silent-failure sweep r2 (2026-12-10)

Scope: `git diff 680e462..HEAD -- App Packages Widgets WatchApp`. Read-only review; fixes tracked below.

| # | Sev | Where | Problem | Fix | Status |
|---|---|---|---|---|---|
| 1 | P1 | CookingModeView mic toggle | Permission prompt resolves after the user turned the mic off / left the screen; `start()` runs anyway, mic listens while the icon says off | Guard `listensForCommands` after `prepare()`, in `onFinish` and `restartListening`; keep the task and cancel it | fixed |
| 2 | P2 | StepSpeaker | The cut-off utterance's `didCancel` arrives after the next `speak`, clears `isReading`, the app listens to its own voice | Only the current utterance fires `onFinish` | fixed |
| 3 | P2 | CookingModeView state change | Denied permission switches voice commands off without a word; while reading the guard skips denied states | Show a message; handle denied/unavailable regardless of `isReading` | fixed |
| 4 | P2 | GeminiAIService chat stream | Stream error after partial text returns the truncated reply as a full answer | Throw `unavailable` when the stream breaks | fixed |
| 5 | P2 | NeYesemApp `sign_up` | Logged on every sign-in, not only new accounts | Log only for `email_new` / `isNewUser`, consume the value | fixed |
| 6 | P2 | SubscriptionStore trial reminder | `.introductory` also covers paid intro offers; reminder also for users who turned off renewal | Require `offerPaymentMode == .freeTrial` and `willAutoRenew` | fixed |
| 7 | P2 | PremiumStatusView | Paywall sheet hangs off the upgrade card that disappears on purchase | Attach presentations to the always-present row | fixed |
| 8 | P2 | KitchenStore waste counter | Undo of an expired removal keeps the waste count; "Bitti mi?" counts eaten food as waste; restore drops `noExpiry` | Undo decrements; finished path `countsWaste: false`; restore passes `noExpiry` | fixed |
| 9 | P3 | RemoteFlags `ai_daily_cap` | Unparseable value silently disables the cap | Log parse failures | fixed |
| 10 | P3 | KitchenStore.freeze | Freezing a "no date" item stamps a date | Keep date untouched when `noExpiry` | fixed |
| 11 | P3 | Sync deletions decode | Corrupt tombstones silently dropped | Accept (logging not available in Core); documented | wontfix |
| 12 | P3 | cookingStarted | May log twice on re-appear | Log once per view life | fixed |
| 13 | P3 | StepSpeaker audio session | `try?` swallows session errors | Log | fixed |

Clean: tombstone merge logic, ChefChatView `streamingReply` reset paths, AIClient daily budget, `UsageCloudCounter.withTimeout`.
