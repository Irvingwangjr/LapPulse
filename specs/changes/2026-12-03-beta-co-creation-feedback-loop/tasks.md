# Tasks: Beta Co-Creation Feedback Loop & Targeted TestFlight Delivery

## Phase 1A — In-App Beta Co-Creation Feedback
- [x] Add `LapFeedbackSubmission` validation & cooldown logic + `LapObservability.submitUserFeedback(...)` using `SentryFeedback(source: .custom)` with zero screenshots/HealthKit data.
- [x] Expose `LapTelemetry.isBetaBuild` (`channel != "app_store"`) and track `feedback_submitted` (metadata only, no raw text/PII) + `feedback_sheet` dwell time.
- [x] Build `LapPulse/Views/LapFeedbackSheet.swift` matching `PoolPalette` design system (category chips, 3–500 char input, optional nickname, cooldown/sent/unavailable states).
- [x] Wire entry points in `SettingsView.swift` (always available) and `ContentView.swift` (subtle beta pill shown only when `LapTelemetry.isBetaBuild`).
- [x] Add all new UI strings to all 5 locales (`en`, `zh-Hans`, `ja`, `de`, `es`) and register new source file in `LapPulse.xcodeproj/project.pbxproj`.

## Phase 1B — Automated TestFlight & VIP Group Distribution
- [x] Create `scripts/asc_distribute_testflight.py` (poll `VALID`, set `en-US` + `zh-Hans` `whatsNew`, resolve/optionally create `beta_group`, attach build, submit `betaAppReviewSubmissions`, write `$GITHUB_STEP_SUMMARY`).
- [x] Update `.github/workflows/ios-release.yml` with `beta_group`, `create_group_if_missing`, and `whats_new` inputs plus the cost-saving `ubuntu-latest` `distribute-testflight` job.

## Phase 1C — Human-Gated Sentry Feedback Triage CLI
- [x] Create `scripts/sentry_feedback_to_issue.py` to list Sentry User Feedback items and promote approved ones into `Irvingwangjr/LapPulse` GitHub Issues with `agent:ready` or `agent:auto-merge`.

## Verification & Ship
- [x] Add unit tests covering feedback validation, cooldown, and telemetry privacy scrubbing; update `TEST_PLAN.md` to maintain 100% coverage.
- [x] Run `scripts/preflight_audit.py --project LapPulse`, full `LapPulseTests`, and `LapPulseUITests`.
- [ ] Dispatch `ios-release.yml` and verify **Build #18** automatically distributes and auto-approves to `LapPulse Swim Friends` end-to-end.
- [ ] Sync `specs/baseline/` and archive proposal upon merge.
