# Design: Beta Co-Creation Feedback Loop & Targeted TestFlight Delivery

## 1. App-Side Feedback Architecture

### 1.1 Channel Detection
- Reuse existing `LapTelemetry.currentChannel` (`"testflight"`, `"debug"`, `"app_store"`), exposed via a helper `LapTelemetry.isBetaBuild: Bool` (`channel != "app_store"`).
- **Entry points**:
  - `SettingsView`: Always shows a clean `betaCoCreationCard` ("Beta Co-Creation / Share a Wish or Bug") above `legalCard`.
  - `ContentView`: Only when `LapTelemetry.isBetaBuild` is `true`, renders a compact, non-obtrusive top-trailing or floating pill button (respecting Dynamic Type and bottom tab bar clearance) to open `LapFeedbackSheet` from any tab in 1 tap.

### 1.2 `LapFeedbackSheet` UI & States
- **Fields**:
  - `category`: `enum FeedbackCategory: String, CaseIterable` (`wish`, `bug`, `ux`) rendered as 3 selectable capsule chips.
  - `message`: `TextEditor` / multiline `TextField` with placeholder, live character counter (`0 / 500`), trimmed length guard `3...500`.
  - `nickname`: Optional single-line `TextField` (max 40 chars, e.g., Xiaohongshu nickname) with caption explaining optional credit in TestFlight *What's New*.
- **States**:
  - `idle` (submit disabled until trimmed message >= 3 chars and not in cooldown)
  - `submitting` (brief progress indicator, prevents double submission)
  - `cooldown` (30s monotonic `CACurrentMediaTime()` cooldown after a successful send to prevent duplicate spam)
  - `sent` (friendly confirmation card: received + optional TestFlight update expectation + "Done" button)
  - `unavailable` (if Sentry DSN is empty in local Debug without DSN, shows clear dev notice instead of silently pretending to send)
- **Visual Design**: Matches existing `PoolPalette` dark aquatic glass language (no nested boxes, hairline separators, accessible contrast, works cleanly on 375pt iPhone SE).

### 1.3 Sentry & PostHog Integration
- Add `LapObservability.submitUserFeedback(category:message:nickname:originScreen:) -> Bool`:
  - Formats message as:
    `[<category>] [screen:<originScreen>] [v<version>+<build>] <trimmedMessage>`
  - Creates `SentryFeedback(message: formatted, name: cleanedNickname, email: nil, source: .custom, associatedEventId: nil, attachments: nil)` and calls `SentrySDK.capture(feedback:)`.
  - Explicitly passes `attachments: nil` and `email: nil` (no screenshots, no HealthKit data).
  - Emits structured log (`SentrySDK.logger.info("Submitted user feedback")`) and PostHog event:
    `LapTelemetry.track("feedback_submitted", properties: ["category": category.rawValue, "origin_screen": originScreen, "has_nickname": nickname != nil])` (never sends `message` or `nickname` to PostHog).
  - Track dwell time for `"feedback_sheet"` via `LapDwellTracker`.

## 2. CI / Automated TestFlight Distribution (`ubuntu-latest` Follow-Up Job)

### 2.1 Cost-Optimized Two-Job Pipeline in `.github/workflows/ios-release.yml`
- **Job 1 (`build-and-upload`, `runs-on: xcode-27`)**:
  - Builds, signs, verifies `com.apple.developer.healthkit`, uploads Build `$GITHUB_RUN_NUMBER`, and outputs `build_number=${{ github.run_number }}`.
- **Job 2 (`distribute-testflight`, `runs-on: ubuntu-latest`, `needs: build-and-upload`)**:
  - Runs when `inputs.target == 'beta'` and `!inputs.skip_upload`.
  - Uses pure Python stdlib + `openssl` (zero third-party pip deps) in `scripts/asc_distribute_testflight.py`:
    1. Resolves target Beta Group by `inputs.beta_group` (default: `LapPulse Swim Friends`). If `inputs.create_group_if_missing == true` and not found, creates a new external Beta Group with `publicLinkEnabled: true` and prints the brand-new private/VIP TestFlight link in the GitHub Actions job summary!
    2. Polls `/v1/apps/6840357950/buildUploads` & `/v1/builds/{id}` for `cfBundleVersion == build_number` until `processingState == "VALID"` (20s interval, up to 15 min).
    3. Updates `betaBuildLocalizations` (`en-US` and `zh-Hans`) with `inputs.whats_new` (sanitized default if blank).
    4. Attaches Build to ONLY the resolved `beta_group`.
    5. Calls `POST /v1/betaAppReviewSubmissions` (idempotent if already submitted) and verifies `externalBuildState` / `betaReviewState`, printing a Markdown summary to `$GITHUB_STEP_SUMMARY`.

### 2.2 Dedicated Single-User VIP Branch Workflow
1. Create branch `exp/<tester-slug>` from `feat/beta-lab` (or `main`).
2. Dispatch `ios-release.yml` on `ref: exp/<tester-slug>` with:
   - `beta_group: "VIP-<tester-slug>"`
   - `create_group_if_missing: true`
   - `whats_new: "✨ 专属体验版：已实现 @<nickname> 的建议 ..."`
3. Only that VIP Beta Group receives that Build; the main `LapPulse Swim Friends` group stays untouched.

## 3. Human-Gated Triage CLI (`scripts/sentry_feedback_to_issue.py`)
- Uses `sentry api` (via existing authenticated `/Users/bytedance/.local/bin/sentry`) to list feedback issues (`is:unresolved issue.category:feedback` on `pulse-xt/lappulse-ios`).
- Interactive or `--promote <issue-id> --label agent:ready|agent:auto-merge` mode creates a sanitized GitHub Issue via `gh issue create --repo Irvingwangjr/LapPulse` with Goal, User Context, and Acceptance Criteria, enforcing human review before `agent-ci` picks it up.

## 4. Verification Plan
- **Unit Tests**:
  - Feedback payload validation (min/max length, trimming, nickname sanitization, cooldown enforcement).
  - Verify PostHog `feedback_submitted` telemetry never leaks `message` or `nickname` keys and respects HealthKit forbidden-key firewall.
  - Python unit/dry-run test for `scripts/asc_distribute_testflight.py` argument parsing and localization formatting.
- **UI & Build Verification**:
  - `scripts/preflight_audit.py --project LapPulse` (5 locales parity + banned copy check).
  - `xcodebuild test` (`LapPulseTests` + `LapPulseUITests` on iPhone 16 Pro Max).
  - Live CI `workflow_dispatch` on `beta` producing **Build #18**, verifying automatic `distribute-testflight` job attaches and auto-approves Build #18 on `LapPulse Swim Friends` with zero manual API calls!
