# Proposal: Beta Co-Creation Feedback Loop & Targeted TestFlight Delivery

- **Date**: 2026-12-03
- **Status**: Draft (Awaiting Approval)
- **Target Repo**: `Irvingwangjr/LapPulse`

## Why
Early Xiaohongshu and TestFlight swimmers rarely have GitHub accounts and will drop off if asked to file GitHub Issues manually. At the same time, our biggest growth differentiator as an indie studio is **ultra-fast co-creation**: letting a tester submit a 10-second wish or bug report inside LapPulse, triaging it in 1 second into `agent-ci`, and shipping a fresh TestFlight build straight to their iPhone (with their nickname credited in *What's New*) within ~15–20 minutes — including optional single-tester VIP Beta Groups for custom experimental branches.

## What Changes
1. **In-App 10-Second Beta Co-Creation Sheet (`LapFeedbackSheet`)**
   - Accessible via a clean card in `SettingsView`, plus a subtle TestFlight/Debug-only quick-entry pill (`channel != "app_store"`) so beta testers immediately notice it without cluttering App Store production UI.
   - Category chips: `Wish / Idea`, `Bug Report`, `UX Feedback`.
   - Single short message field (3–500 chars) + optional nickname/handle (for *What's New* credit; anonymous by default, no email required).
   - Submits directly via existing **Sentry Cocoa 8.58.4 `SentryFeedback`** API (`zero` new dependencies, `zero` backend servers, `zero` embedded GitHub tokens) and logs a privacy-safe PostHog event (`feedback_submitted` with category & origin screen only — never raw text).
   - Full 5-locale localization (`en`, `zh-Hans`, `ja`, `de`, `fr`).
2. **One-Click Automated TestFlight Distribution & VIP Group Targeting**
   - Add `scripts/asc_distribute_testflight.py` and extend `.github/workflows/ios-release.yml` (`workflow_dispatch`) with:
     - `beta_group` input (default: `LapPulse Swim Friends`; supports any named external VIP group for single-user experimental branches).
     - `whats_new` input (e.g., `"✨ Implemented @SwimmerXX's wish: ..."`).
   - Automatically waits for ASC `processingState == VALID`, sets localized `whatsNew`, attaches the build ONLY to `beta_group`, and submits `betaAppReviewSubmissions` so same-version TestFlight builds auto-approve to `IN_BETA_TESTING` and push an iOS TestFlight update alert with zero manual babysitting.
3. **Human-Gated Triage CLI (`scripts/sentry_feedback_to_issue.py`)**
   - Lists recent Sentry User Feedback items from `pulse-xt/lappulse-ios` and promotes a chosen item into a structured GitHub Issue on `Irvingwangjr/LapPulse` (`agent:ready` or `agent:auto-merge`), keeping a strict human approval gate before `agent-ci` executes.

## Non-Goals
- **No unmoderated user-input → `agent-ci` auto-execution** (prevents prompt injection, unsafe code changes, and CI quota abuse).
- **No custom backend / Cloudflare Worker** in Phase 1 (can be Phase 2 if feedback volume warrants a public wish-wall).
- **No automatic screenshot or HealthKit data attachment** in feedback payloads.
- **No changes to App Store v1.0 (`Build #15`)** currently `WAITING_FOR_REVIEW`.

## Impact & Risks
- **Privacy & HealthKit Guideline 5.1.3**: Strictly opt-in user-typed text + optional handle; zero raw health/workout metrics, zero device identifiers beyond Sentry's anonymous install ID, zero forced PII. (Sync `docs/privacy.html` & ASC Privacy Labels before submitting v1.1 to App Store Review.)
- **Spam / Accidental Double-Tap**: Mitigated by client-side 30s cooldown, trim/length validation (3–500 chars), and Sentry free-tier rate limits.
- **CI Runtime / Quota**: Waiting for ASC processing inside `ios-release.yml` adds ~5–10 min to the macOS runner if done in the macOS job — therefore the ASC distribution step MUST run in a separate lightweight **`ubuntu-latest`** job (`needs: build-and-upload`) so it costs 10× fewer Actions minutes than macOS!
