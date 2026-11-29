# Change Proposal: Swim Data Accuracy (HealthKit Laps & Pool-Aware PRs) + ASO Copy Hygiene

- **Date**: 2026-11-29
- **Status**: Proposed (delivered as PR against `main` for review)
- **Target Build**: LapPulse v1.0.0 (pre-submission hardening)

## Why
1. **Lap double-counting from HealthKit.** `parseLaps` treated both `HKWorkoutEventType.lap` and `.segment` events as laps. Apple Watch pool swims write one `.lap` per pool length *and* `.segment` events spanning each set of several lengths, so every set appeared twice. Distance, strokes, SWOLF, pace and PRs were all inflated or corrupted for real Apple Watch data — the core promise of the app.
2. **PRs compared across pool lengths.** Best SWOLF (overall/per stroke) and fastest lap compared 25 m, 50 m and 25 yd laps directly, so a short-course or yard pool always "won". The "Fastest 100" tile actually showed the best whole-session *average* active pace, which is misleading.
3. **App Store Guideline 2.3.7 risk.** Keywords contained third-party trademarks (`garmin`, `佳明`). `app.yaml` still held old competitor-bashing copy ("buggy watch apps", "crashes", "崩溃", "零账号", "$180", "Abstürze", "se cierren") that could leak into a submission.
4. **Missing preflight gate.** `AGENTS.md`, `TEST_PLAN.md` and `LOCALIZATION_PLAYBOOK.md` reference `scripts/preflight_audit.py`, which did not exist.

## What Changes
1. New pure, HealthKit-free `SwimLapParser` (`LapPulse/Services/SwimLapParser.swift`) that selects only `.lap` events (falls back to `.segment` when there are zero `.lap` events) and builds `SwimLap`s from plain structs. `HealthKitSwimService.parseLaps` maps HK objects into those structs and delegates.
2. `SwimAnalyticsEngine.computeRecords`: lap-level records (fastest lap, best SWOLF overall + per stroke) are computed only for the swimmer's **most common pool length** and exposed with `lapRecordsPoolLengthMeters`. Open-water laps no longer feed SWOLF PRs.
3. "Fastest 100" renamed to **"Best Avg Pace"** in code (`bestAveragePace*`) and in all 5 locales (`pr.best_avg_pace`). New caption `pr.pool_scope` shows which pool the lap PRs belong to.
4. `fastlane/metadata.json`: remove `garmin` / `佳明` from keywords; "fastest 100 pace" wording aligned. `app.yaml` locales synced to the cleaned metadata.
5. New `scripts/preflight_audit.py` (key parity, format-specifier parity, metadata limits, banned copy) wired into `ios-ci-qa.yml`; CI banned-copy grep extended to `fastlane/metadata.json` and `app.yaml`.

## Non-Goals
- No change to `TARGETED_DEVICE_FAMILY` (iPad support is an owner decision; iPad requires iPad screenshots).
- No true "fastest 100 from consecutive laps" record (possible follow-up).
- No re-sync/migration of already-cached sessions — laps are re-derived from HealthKit on every fetch, so the fix applies on next sync. User LapFixer overrides persist as-is.
- Descriptions may still factually mention "Garmin (via Apple Health)" compatibility; only keyword-field trademarks are removed.

## Edge Cases
- Workouts with `.segment` events only (older/third-party writers) → segments used as laps (previous behavior for those).
- Workouts with no lap/segment events → existing distance-sample and summary-lap fallbacks unchanged.
- Swimmer with equal session counts in two pool lengths → tie broken by most recent session.
- Only open-water swims → `lapRecordsPoolLengthMeters == nil`, lap PRs nil, best avg pace still computed.
- Yard pools (22.86 m) are bucketed at 0.1 m so they never merge with 25 m.

## Tasks
See [tasks.md](tasks.md).
