# Proposal: LapPulse V1.0 MVP — On-Device Apple Watch & Multi-Watch Swim Analyzer

> **Status**: Proposed (Awaiting User Confirmation before writing business Swift code)  
> **Project Root**: `/Users/bytedance/workspace/agent-workspace/LapPulse`  
> **Evidence Base**: [docs/MARKET_RESEARCH.md](../../../docs/MARKET_RESEARCH.md)

---

## 1. Why
Based on our live audit of 9 top swimming apps across US, Japan, and Germany (~200 real reviews) + Reddit (`r/Swimming`, `r/AppleWatch`) + Japanese swimmer forums:
- **Severe dissatisfaction with incumbent Watch apps**: `Swim.com` (74% ≤3★ recent) and `MySwimPro` (58% ≤3★ recent, $119–$179/yr) fail primarily because their third-party Apple Watch apps crash mid-swim or mis-sync.
- **Unmet post-swim analysis & editing needs**: Swimmers love Apple's native Watch Workout reliability, but hate that Apple Fitness cannot **fix miscounted laps / wrong stroke styles**, lacks **plain-language SWOLF coaching**, mixes rest into pace on Strava, and has ugly share screenshots.
- **Japan & Germany wide-open blue ocean**: None of the US top 3 (`MySwimPro`, `Swim.com`, `FORM Swim`) support Japanese; Japan's #1 manual swim log (`4.06★`, 266 ratings) bombards users with full-screen ads and lacks monthly charts/goals.

`LapPulse` fills this exact gap as a **100% on-device, zero-watch-crash, 5-language native iOS swim telemetry & PR companion**.

---

## 2. What Changes (V1.0 MVP Scope)

### A. Data & Calculation Layer (`Models/` & `Services/`)
1. **Domain Models (`SwimSession.swift`, `SwimOverride.swift`)**:
   - Unified `SwimSession` struct representing either a live HealthKit swim workout, a manual swim log, or a built-in realistic sample workout:
     - Pool length (`25m`, `50m`, `25yd`, `33.3m`, or Open Water), source device name (`Apple Watch`, `Garmin Connect`, `COROS`, `Manual`, `Sample`).
     - Per-lap `SwimLap` array (`index`, `distanceMeters`, `durationSeconds`, `strokeCount`, `strokeStyle: SwimStrokeStyle`, `heartRateBpm?`, `isRest`, `isUserEdited`).
     - Heart rate samples + 5-zone distribution (`Zone 1`–`Zone 5`).
   - SwiftData `@Model SwimWorkoutOverride` keyed by `workoutUUID`: stores non-destructive user edits (deleted phantom laps, added missed laps, stroke-style overrides, pool-length override, custom notes) + `@Model ManualSwimRecord` for manual logging.
2. **Analytics Engine (`SwimAnalyticsEngine.swift`)** *(pure Swift, unit-testable)*:
   - **Active Swim Pace** (`/100m` or `/100yd`) strictly excluding rest intervals, alongside **Rest Time** & **Total Elapsed Time**.
   - **SWOLF** (`lapSeconds + lapStrokes`), **DPS** (`meters / stroke`), **Stroke Rate (SPM)**, and per-stroke-style aggregation (`Freestyle / Breaststroke / Backstroke / Butterfly / Kickboard / Mixed`).
   - **On-Device Plain-Language Coach Insights**: deterministic localized takeaways (Negative Split praise, late-session SWOLF drift warning, stroke-efficiency improvement vs 30-day average, New PR alert).
   - **PR Engine (`SwimPersonalRecords`)**: auto-computes all-time fastest 100m/100yd active pace, fastest single lap, best (lowest) SWOLF overall & per stroke, longest single swim, weekly streak, and fun annual distance landmarks (e.g. English Channel 33.8 km progress %).
   - **CSS (Critical Swim Speed) Calculator**: `(400 - 200) / (T400 - T200)` → computes Easy / Aerobic Threshold (CSS) / Sprint target pace zones.
3. **Apple HealthKit Reader (`HealthKitSwimService.swift`)**:
   - Read-only authorization for `HKWorkoutType`, `distanceSwimming`, `swimmingStrokeCount`, `activeEnergyBurned`, `heartRate`.
   - Parses `HKWorkout` (`workoutActivityType == .swimming`), `HKMetadataKeyLapLength`, `HKMetadataKeySwimmingLocationType`, `workoutEvents` (`.lap`, `.segment`, `HKMetadataKeySwimmingStrokeStyle`), and per-lap quantity samples.
   - Graceful fallback when HealthKit is unavailable (Simulator) or empty → offers 1-tap **Realistic Demo Pool Data (6 multi-lap swims)** so users & Apple Reviewers see full depth immediately.
4. **Unit & Export Services (`SwimUnitPreference.swift`, `SwimCSVExporter.swift`)**:
   - Auto-defaults to Yards (`yd / 100yd`) for US measurement locale and Meters (`m / 100m`) for JP/DE/ES/ZH, with 1-tap Settings switch.
   - Clean UTF-8 CSV exporter for Pro users.

### B. Distinct Pool-Telemetry SwiftUI Interface (`Views/`) — Zero 4.3(a) Overlap with SubPulse
Visual identity: **Deep Pool Teal / Ocean Cyan (`#0284C7` / `#06B6D4` / `#0F172A`)**, lane-line grid accents, monospaced telemetry numerals, and swim-specific navigation (completely distinct from SubPulse's purple/orange finance cards):
1. **Tab 1 — Pool Hub (`PoolHubView.swift`)**:
   - Monthly swim distance ring & goal tracker + **Monthly Swim Calendar Heatmap** (directly answering JP #1 app complaints).
   - Latest Swim "Quick Debrief" card (Active Pace, SWOLF grade badge, 1-line Coach Insight, `NEW PR` gold pill).
   - Recent sessions feed (free tier: 5 most recent full sessions; Pro: unlimited history) + 1-tap Manual Add & HealthKit Refresh.
2. **Tab 2 — Session Detail + 1-Tap Lap Fixer (`SwimDetailView.swift`, `LapFixerSheet.swift`)**:
   - Hero telemetry strip (Active Pace vs Rest Time, Distance, SWOLF, Avg/Max HR).
   - Swift Charts **Per-Lap Pace & SWOLF Bar/Line Chart** + **Stroke Breakdown Bars** + **5-Zone Heart Rate Bar**.
   - Plain-language **Coach Debrief Card** + **"What is SWOLF?"** 1-tap explainer sheet.
   - **1-Tap Lap & Stroke Fixer**: fix miscounted laps (+1 / delete phantom lap), re-tag wrong stroke style, or override pool length (`25m / 50m / 25yd`) with instant live recalculation.
   - **4:5 Pool Session Share Card (`SwimShareCardView.swift`)**: `ImageRenderer @3x` + native `ShareLink` (distance, active pace, SWOLF, `NEW PR` badge, mini lap rhythm bars, `LapPulse` watermark — zero Photo Library permissions).
3. **Tab 3 — PRs, Trends & CSS (`RecordsAndTrendsView.swift`)**:
   - **PR Medal Wall** (Fastest 100m/yd, Fastest Lap, Best SWOLF by stroke, Longest Swim) + Annual Landmark progress bar (English Channel / Pool Lengths).
   - 30/90-day **SWOLF & Pace Progression Charts** filterable by stroke style (Pro).
   - Interactive **CSS (Critical Swim Speed) Zone Calculator**.
4. **Tab 4 — Settings (`SettingsView.swift`)**:
   - HealthKit sync status & Demo Data toggle, Metric/Imperial (`m` vs `yd`) picker, Weekly/Monthly distance goal, StoreKit 2 Pro status (Monthly / Yearly 7-day trial / Lifetime `$29.99 / ¥4,800`), CSV Export, Rate LapPulse, Privacy/Terms.

### C. Compliance, Entitlements & 5-Locale Transcreation
- `LapPulse/LapPulse.entitlements`: `com.apple.developer.healthkit = true`.
- `Info.plist` + 5-locale `InfoPlist.strings` (`NSHealthShareUsageDescription`) + 5-locale `Localizable.strings` (`en`, `ja`, `de`, `es`, `zh-Hans`).
- `project.yml` updated for HealthKit entitlements + XcodeGen + GitHub Actions `xcode-27` Cloud Signing TestFlight workflow.

---

## 3. Non-Goals (Strictly Out of Scope for V1.0)
- **No watchOS app** (deliberately leveraging Apple's rock-solid native Watch Workout app to avoid the 52–74% crash complaints hitting competitors).
- **No cloud accounts, servers, ads, or third-party analytics SDKs** (`Data Not Collected` App Privacy label).
- **No Garmin OAuth backend** (Garmin/COROS/Suunto work via Apple Health sync in V1.0; offline local `.FIT` file import is queued cleanly for `V1.0.1` once V1.0 ships and colleague validates real Watch data).
- **No structured workout video library / AI chat coach**.

---

## 4. Key Edge Cases & Mitigations
1. **Zero HealthKit Data / Simulator / Apple Reviewer**: Auto-prompts 1-tap Demo Mode with 6 realistic multi-lap sessions (including a freestyle PR and mixed-stroke set) so Review 2.1 passes cleanly without needing a physical Watch swim.
2. **Missing Stroke Count or Open Water**: Open-water or third-party HealthKit workouts without `lapLength` or `swimmingStrokeCount` gracefully hide SWOLF/DPS columns and show distance, active pace, duration, and heart rate — zero `NaN` or division-by-zero crashes.
3. **Apple Watch 1-Stroke = 2-Arm SWOLF Confusion**: Inline metric tooltip explains Apple Watch stroke counting clearly and highlights personal trend delta rather than arbitrary global grades.
4. **HealthKit Capability on Bundle ID**: Enable `HEALTHKIT` capability via ASC API before running Xcode 27 cloud archive so Automatic Cloud Signing succeeds on the first try.

---

## 5. Implementation Tasks
1. Configure `LapPulse.entitlements`, `Info.plist` (`NSHealthShareUsageDescription`), `project.yml`, and `LapPulse.storekit` (Monthly / Yearly 7d trial / Lifetime `$29.99`).
2. Build Models, `SwimAnalyticsEngine` (Active Pace, SWOLF, DPS, PRs, CSS, Coach Insights), `SampleSwimData`, and `HealthKitSwimService`.
3. Build the 4 Deep-Pool Telemetry SwiftUI views + `LapFixerSheet` + `SwimShareCardView` + `PaywallView` + `ReviewPrompter`.
4. Author 5-locale native transcreation (`en`, `ja`, `de`, `es`, `zh-Hans`) + `InfoPlist.strings` + run `preflight_audit.py` (100% pass).
5. Push to new private repo `Irvingwangjr/LapPulse`, enable `HEALTHKIT` capability on Bundle ID via ASC API, run `xcode-27` cloud build, and deliver **TestFlight Build #1** so your colleague can test with real Apple Watch swim data!
