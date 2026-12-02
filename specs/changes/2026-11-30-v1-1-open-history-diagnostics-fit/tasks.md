# Tasks: LapPulse v1.1 — Open History, Calories, Diagnostics & .FIT Export

## 0. Branch & Spec Setup
- [x] Sync feature branch `feat/v1-1-open-history-diagnostics-fit` cleanly from `main` (never push directly to `main`, never disrupt v1.0 ASC review)
- [x] Add v1.1 leaf nodes to `TEST_PLAN.md` before coding (34 / 34 = 100% automated)

## 1. P0-1 Open History & Deep-Analysis Pro Gating
- [x] Update `SwimLogListView.swift` so all historical swims open `SwimDetailView` (remove hard row lock; compute `isDeepAnalysisUnlocked` from full chronological index)
- [x] Update `SwimDetailView.swift` to keep Hero Telemetry (incl. Calories), Context, and 4:5 Share Card free on all swims, while gating deep diagnostics, lap charts/splits, and historical Lap Fixer behind a crisp Pro preview card + `proDeepAnalysisUnlockButton` on swims beyond the 5 most recent for non-Pro users
- [x] Update `PaywallView` / localization bullets to reflect open history + Pro deep analysis & `.FIT` export

## 2. P0-2 Active Calories UI & Export
- [x] Display `activeEnergyKcal` pill in `SwimDetailView` hero strip (hidden if nil/0)
- [x] Display calories in `SwimLogListView` row metadata and `PoolHubView` latest swim debrief
- [x] Ensure `SampleSwimData.swift` populates realistic calories and `SwimCSVExporter.swift` includes `Calories(kcal)`

## 3. P1-1 Upgraded On-Device Coach Diagnostics
- [x] Implement stroke-vs-cadence attribution, fatigue inflection lap detection, interval structure detection, cross-session HR aerobic efficiency, and CSS-grounded `NextSwimFocus` in `SwimAnalyticsEngine.swift`
- [x] Render upgraded Coach Debrief & "Next Swim Focus" card cleanly in `SwimDetailView.swift` (OLED editorial aesthetic, zero clutter)

## 4. P1-2 Non-Destructive `.FIT` Binary Exporter
- [x] Implement pure-Swift FIT 2.0 encoder (`LapPulse/Services/SwimFITExporter.swift`) consuming post-Lap-Fixer corrected laps, strokes, pool length, HR, and calories
- [x] Wire `.FIT` export action into `SwimDetailView.swift` toolbar (Pro-gated via `StoreManager`, native Share Sheet)

## 5. Localization, ASO & Verification
- [x] Transcreate all 31 new keys across all 5 locales (`en`, `zh-Hans`, `ja`, `de`, `es`) with `plutil` & format-specifier parity
- [x] Refine JP/DE ASO keywords in `app.yaml` & `fastlane/metadata.json` for v1.1 (avoiding JP sleep-app & DE card-game collisions)
- [x] Add XCTests (diagnostics, `.FIT` CRC/header/records, post-Lap-Fixer trends/PR/CSV/FIT consistency) & update `LapPulseUITests`
- [x] Run `xcodebuild test` (22/22 unit + 9/9 UI passed), dual `preflight_audit.py` (100% pass), and open PR on `Irvingwangjr/LapPulse`
