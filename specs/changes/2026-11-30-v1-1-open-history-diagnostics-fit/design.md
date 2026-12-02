# Design: LapPulse v1.1 — Open History, Calories, Diagnostics & .FIT Export

## 1. Free vs. Pro Entitlement Boundary

```text
SwimLogListView
  └── Every row (0 ..< N) is tappable -> opens SwimDetailView(session, isDeepAnalysisUnlocked)
        where isDeepAnalysisUnlocked = storeManager.isPro || globalSessionIndex < AppConfig.freeItemLimit (5)

SwimDetailView
  ├── [ALWAYS FREE] Borderless Hero Telemetry (Distance, Active Pace, Swim/Rest Time, Calories kcal, SWOLF pill, DPS, Avg HR)
  ├── [ALWAYS FREE] Session Context (RPE, Gear Tags, Notes)
  ├── [ALWAYS FREE] 4:5 Share Card (toolbar)
  ├── [IF isDeepAnalysisUnlocked]
  │     ├── Coach Diagnostics Card (Why + Inflection + Aerobic HR + Next-Swim 1-Set Focus)
  │     ├── Per-Lap Pace & SWOLF Chart
  │     ├── Stroke Breakdown Card
  │     ├── Heart Rate Zones Card
  │     ├── Lap Splits Table
  │     └── Toolbar: Lap Fixer (free on recent 5, Pro on older)
  ├── [IF !isDeepAnalysisUnlocked]
  │     └── Locked Deep Analysis Preview Card (blurred telemetry teaser + `proDeepAnalysisUnlockButton` -> Paywall)
  └── Toolbar: Export .FIT (Pro-gated with subtle Pro badge if !isPro; triggers ShareLink / UIActivityViewController if Pro)
```

### Edge Cases
- **Stroke filtering in `SwimLogListView`**: `globalSessionIndex` MUST be resolved against the full chronologically sorted `sessions` array (not `filteredSessions`), so filtering by Butterfly does not accidentally unlock the 20th oldest swim or lock the 2nd newest swim.
- **Paywall dismissal & live unlock**: Because `storeManager.isPro` is observed via `@Environment(StoreManager.self)`, purchasing Pro inside `SwimDetailView` immediately unblurs deep sections without dismissing the sheet.
- **Zero/missing calories**: When `activeEnergyKcal == nil || activeEnergyKcal <= 0`, omit the calorie pill cleanly (never render `0 kcal`).

## 2. Upgraded On-Device Coach Diagnostics (`SwimAnalyticsEngine`)

Extend `CoachInsight` (or add optional `category: InsightCategory` + `nextSetRecommendation: NextSwimFocus?` on `SwimSessionMetrics`) while remaining 100% pure, deterministic, and unit-testable:

1. **Stroke Efficiency Attribution (`InsightCategory.efficiency`)** — on single-stroke pool sets with `>= 6` laps and valid stroke counts:
   - Compare 1st half vs. 2nd half `avgStrokesPerLap`, `avgPacePer100m`, and `avgSPM`:
     - `paceDeltaPct > +3.5%` & `strokeDelta >= +1.0`: **Form / Catch Breakdown** (*"More strokes per lap yet slower pace — high-elbow catch is slipping under fatigue."*)
     - `paceDeltaPct > +3.5%` & `strokeDelta < +1.0` & `spmDelta <= -1.5`: **Aerobic / Cadence Fade** (*"Stroke count stayed crisp, but cadence dropped — endurance/breathing rhythm limit."*)
     - `paceDeltaPct <= -1.0%` & `strokeDelta <= 0`: **Efficient Negative Split** (*"Faster finish with same or fewer strokes — strong glide & pacing."*)
2. **Fatigue Inflection Point (`InsightCategory.inflection`)** — on single-stroke sets with `>= 8` laps:
   - Compute baseline cruise pace from laps `2..4` (skipping lap 1 dive/push-off spike).
   - Find first sustained drop where 2 consecutive laps are `>= 6%` slower than cruise pace; report exact lap index and cumulative distance (formatted in `m` or `yd`).
3. **Structured Interval Detection (`InsightCategory.structure`)**:
   - Identify interval clusters separated by rest `>= 10s` (or explicit rest laps); report set structure summary (e.g., `6 intervals · work ratio 81%`) and interval-to-interval consistency.
4. **Cross-Session Aerobic Efficiency (`InsightCategory.aerobic`)**:
   - Compare current session `averageHeartRate` against prior 30-day same-primary-stroke, same-pool-length sessions whose active pace is within `±5%` of today's pace.
   - If `hrDelta <= -4 bpm`, report positive aerobic adaptation; if `hrDelta >= +6 bpm`, suggest an easy recovery swim.
5. **Next-Swim 1-Set Focus (`NextSwimFocus`)**:
   - Derive reference CSS pace: prefer saved `SwimmerProfile` / PR-derived CSS, else `activePace * 0.97` (clamped safely).
   - Map primary detected weakness to 1 actionable main set:
     - Form / stroke drift → `4 × 50m Golf Drill` (target `-1 stroke/lap` at relaxed rest)
     - Aerobic / inflection fade → `8 × 100m` (or `100yd`) at CSS pace, `15–20s` rest, targeting steady strokes on reps 6–8
     - Balanced / strong swim → `6 × 100m` negative-split build set around CSS pace

### Edge Cases
- Mixed-stroke workouts (e.g., `200m Free + 200m Breast`): NEVER trigger single-stroke fade or inflection diagnostics (preserving our existing cross-stroke guard).
- Open-water swims: skip pool-length SWOLF & lap-stroke attribution; keep aerobic HR efficiency & next-set focus safe.
- Very short swims (`< 6` laps): degrade gracefully without false insights.

## 3. Pure-Swift Garmin `.FIT` Binary Exporter (`SwimFITExporter`)

- Implements FIT Protocol 2.0 (little-endian, 14-byte header + CRC-16/IBM `0xCC01` polynomial over header and data records):
  - `file_id` (mesg 0): type=4 (activity), manufacturer=255 (development), time_created (FIT epoch `1989-12-31T00:00:00Z`)
  - `sport` (mesg 12): sport=5 (swimming), sub_sport=17 (lap_swimming) or 18 (open_water)
  - `length` (mesg 101): emitted per lap (active + explicit rest) using **post-Lap-Fixer corrected** `distance`, `duration`, `strokeCount`, `swimStroke` (FIT enum: 0=free, 1=back, 2=breast, 3=fly, 4=drill, 5=mixed), `event=28`, `event_type=1`, `length_type` (1=active, 0=idle)
  - `lap` (mesg 19): session-level lap summary with corrected total distance, active timer time, elapsed time, calories, avg HR
  - `session` (mesg 18): sport=swimming, `pool_length` (scaled `×100` in cm), `pool_length_unit` (0=m, 1=yd), `num_active_lengths`, `total_distance` (`×100`), `total_calories`, `avg_heart_rate`, `max_heart_rate`
  - `activity` (mesg 34): total_timer_time, num_sessions=1, local_timestamp
- Writes sanitized filename `LapPulse-YYYYMMDD-HHmm.fit` to temporary directory for `ShareLink` / system Share Sheet.

## 4. Verification Plan

- Update `TEST_PLAN.md` first (maintaining **100% automated coverage**, zero unchecked leaves).
- Unit tests (`LapPulseTests`):
  - Stroke-breakdown vs. cadence-fade attribution, inflection lap detection, cross-stroke safety, aerobic HR efficiency, and CSS next-set focus.
  - `.FIT` binary header magic `.FIT`, valid header & file CRC-16, correct FIT epoch timestamps, post-Lap-Fixer pool length & active length count parity.
  - Post-Lap-Fixer consistency across Trends, PRs, CSV (with `Calories(kcal)`), and `.FIT`.
- UI tests (`LapPulseUITests`):
  - Update `3.2`: 6th swim row opens `SwimDetailView` showing free hero telemetry + calories, and tapping `proDeepAnalysisUnlockButton` opens Paywall.
  - Verify Coach Diagnostics + Next-Swim Focus + `.FIT` export button accessibility.
- Run `xcodebuild test` + `python3 scripts/preflight_audit.py --project .` across all 5 locales.
