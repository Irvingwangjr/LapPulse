# Proposal: LapPulse v1.1 — Open History, Calories, Deep Swim Diagnostics & .FIT Export

- **Date**: 2026-11-30
- **Source**: [Issue #5](https://github.com/Irvingwangjr/LapPulse/issues/5) (1,079 EN + 487 JP/DE App Store competitor review audit)
- **Target Branch**: `feat/v1-1-open-history-diagnostics-fit` (PR against `main`; does NOT disturb v1.0 currently `WAITING_FOR_REVIEW` on ASC)

## Why

Empirical review analysis across 1,566 real App Store reviews (US/GB/CA/AU/JP/DE) revealed 4 high-leverage gaps in v1.0:
1. **Free-tier history lock creates 1★ review risk**: Locking the 6th+ Apple Health workout row in `SwimLogListView` mirrors the #1 1★ complaint against MySwimPro (*"Swim history trapped behind a paywall"*). Returning Apple Watch swimmers with 50–200 historical swims see 95% of their own Apple Health data locked.
2. **Calories (`activeEnergyKcal`) are already fetched from HealthKit but hidden in UI**: Swim.com receives repeated 1–2★ complaints (including in DE) for missing calories.
3. **Current Coach Insights only restate metrics**: Swimmers pay for *why* pace/SWOLF drifted (stroke-count breakdown vs. cadence fade), *where* fatigue started, cross-session aerobic efficiency (HR vs. pace), and *what to swim next* (1 concrete CSS-based main set).
4. **Corrected swims cannot leave the app**: Swimmers moving from third-party watch apps to native Apple Watch Workout lose Strava sync; exporting post-Lap-Fixer corrected `.FIT` files solves this cleanly without risking HealthKit ring corruption.

## What Changes

1. **P0-1 Free vs. Pro Boundary Rebalance (Open History, Deep Analysis Pro)**:
   - **Always Free (All Historical Swims)**: Full `SwimLogListView` history without row locks; opening any swim in `SwimDetailView` shows full Hero Telemetry (Distance, Active Pace, Active/Rest Time, **Active Calories**, Avg HR, SWOLF summary, DPS), Session Context (RPE/gear/notes), Streak Grid, and 4:5 Share Cards.
   - **Pro-Gated on Historical Swims (`index >= 5` and `!isPro`)** *(recent 5 swims remain fully unlocked as a live trial)*: Deep Coach Diagnostics, Per-Lap Pace/SWOLF Charts, Lap Splits Table, and Historical Lap Fixer.
   - **Pro Across All Swims**: Long-term Trends, PR History, CSV Export, and `.FIT` Export.
2. **P0-2 Active Calories UI + Export**:
   - Surface `activeEnergyKcal` in `SwimDetailView` hero micro-strip, `SwimLogListView` row metadata, `PoolHubView` latest/monthly summary, and `SwimCSVExporter` (`Calories(kcal)` column).
   - Provide realistic calories in `SampleSwimData` and optional/estimated calories for manual swims.
3. **P1-1 Upgraded On-Device Coach Diagnostics (`SwimAnalyticsEngine`)**:
   - **Stroke vs. Cadence Attribution**: Distinguish stroke-count drift (form breakdown / slipping water) from cadence drop (aerobic/breathing fatigue) and true DPS efficiency gains.
   - **Fatigue Inflection Point**: Identify exact lap & cumulative distance where pace degrades significantly on single-stroke sets.
   - **Interval vs. Continuous Recognition**: Detect structured interval sessions and evaluate set-to-set pacing consistency.
   - **Cross-Session Aerobic Efficiency**: Compare HR at comparable pace against recent same-stroke, same-pool-length baseline.
   - **Next-Swim 1-Set Focus**: Generate 1 concrete CSS-grounded main set recommendation tailored to today's weakness.
4. **P1-2 Non-Destructive `.FIT` Binary Exporter (`SwimFITExporter`)**:
   - Zero-dependency Swift Garmin FIT 2.0 binary encoder exporting post-Lap-Fixer corrected pool length, per-lap active/rest lengths, stroke types, stroke counts, heart rate, and calories.
   - Accessible from `SwimDetailView` toolbar via native iOS Share Sheet ("Export .FIT").
5. **P2 Quality & ASO Refinements**:
   - Regression tests proving Trends, PRs, and `.FIT` export consume post-Lap-Fixer overrides consistently (preventing SwimNow's split-trend bug).
   - Full 5-locale cultural transcreation (`en`, `zh-Hans`, `ja`, `de`, `es`) for all new strings + JP/DE ASO keyword cleanup in `app.yaml` / `fastlane/metadata.json` (removing JP `スイミング` sleep-app collision and DE `schwimmen app` card-game collision) ready for v1.1 submission.

## Non-Goals

- **No HealthKit write-back** (`toShare` remains empty — avoids duplicate workouts, broken Activity rings, and new write-permission review friction).
- **No watchOS companion app**, social leaderboards, swim-team/parent/kid features, or video workout libraries.
- **No Apple Foundation Models (iOS 26+ AI) yet** — deferred to v1.2 as an optional prose layer on top of these deterministic diagnostics.
- **No ASC v1.0 modification or release tag push** until v1.0 clears App Review.

## Impact & Risks

- **Monetization**: Shifting from hard row locks to "open basic history + deep analysis Pro" may reduce accidental Paywall opens from frustration taps, while materially reducing 1★ uninstalls and improving high-intent Pro conversion (Lap Fixer on older swims, deep diagnostics, `.FIT` export, trends).
- **Privacy & Compliance**: 100% on-device (`Data Not Collected` unchanged); no new Info.plist permissions required.
- **FIT Interoperability Risk**: Malformed CRC-16 or timestamp epochs can break Strava/Garmin import — mitigated by strict FIT 2.0 CRC-16 + epoch (`1989-12-31T00:00:00Z`) unit verification tests.
