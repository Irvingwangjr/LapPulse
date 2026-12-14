# Design: LapPulse v1.0.1 Real-Device UI & Telemetry Accuracy Polish

## 1. Pool Lengths & Unit System Consistency (`SwimModels.swift`, `SwimProfile.swift`, `RecordsAndTrendsView.swift`)
- `SwimUnitSystem.formatShortPoolLength(_ meters: Double)`:
  - Standard physical pools never convert to fractional decimals:
    - `abs(meters - 25.0) < 0.3` → `"25 m"`
    - `abs(meters - 50.0) < 0.3` → `"50 m"`
    - `abs(meters - 22.86) < 0.5` → `"25 yd"`
    - `abs(meters - 33.33) < 0.4` → `"33.3 m"`
    - Otherwise format in active `self.shortUnit` with clean rounding.
- `SwimProfile` / `SwimOnboardingView`:
  - When initializing defaults for `.imperial`, default `poolLengthMeters = 22.86` (`25 yd`) and snap preset monthly/weekly goal meters to clean round yard increments (`metersFromDisplay(12_000)` → displays `12,000 yd` rather than `13,123 yd`).
- `RecordsAndTrendsView.englishChannelMilestoneCard`:
  - Metric (`unit == .metric`): `"pr.landmark_desc"` using `unit.formatDistance(...)`, `50m` pool lengths (`yearlyDistanceMeters / 50.0`), and `33.8 km`.
  - Imperial (`unit == .imperial`): `"pr.landmark_desc_imperial"` using `unit.formatDistance(...)`, `50 yd` pool lengths (`convertMeters(yearlyDistanceMeters) / 50.0`), and `21.0 mi`.
  - Localized across all 5 `.lproj/Localizable.strings`.

## 2. SWOLF Outlier Guardrails (`SwimAnalyticsEngine.swift`)
- Add static helper `SwimAnalyticsEngine.validSwolfRange(poolLengthMeters: Double) -> ClosedRange<Int>`:
  - If `poolLengthMeters >= 45`: `45...240` (50m Olympic pool; world record ~50, slow recreational ~180–220; rejects glitch `15` and unpaused rest `484`).
  - Else (25m / 25yd short pool): `22...160` (world record ~25–30, beginner ~90–140).
- Apply `validSwolfRange` consistently in:
  1. `analyze(session:)` (`swolfs`, `averageSwolf`, `bestLapSwolf`, `strokeBreakdown` average SWOLF, and Q1 vs Q4 fatigue drift `swolfDrift`).
  2. `computeRecords(sessions:)` (`bestSwolfOverall` and `bestSwolfByStroke`) — replacing the broken `sw >= 15` check.
  3. `analyzeLiteSwolf(_:)` for baseline comparisons.
  4. `SwimDetailView` lap splits row: still shows raw lap duration, and dims/flags outlier SWOLF (`> range.upperBound` or `< range.lowerBound`) as `"—"` (or muted) rather than corrupting session stats.

## 3. UI & Layout Fixes
- **`SwimLogListView.swift` (`sessionRow`)**:
  - Replace the 4-child `HStack` subtitle with a single concatenated `Text`:
    `"\(m.primaryStroke.localizedTitle) · \(SwimFormatters.formatCompactDateTime(session.startDate)) · \(poolLabel)"`
    with `.font(.caption)`, `.lineLimit(1)`, `.truncationMode(.tail)`, `.layoutPriority(1)`.
  - Ensure right-hand Pace + SWOLF column uses `.fixedSize(horizontal: true, vertical: false)` so neither column crushes the other.
- **`SwimDetailView.swift`**:
  - Lap splits row SWOLF `Text`: `.frame(minWidth: 60, alignment: .trailing)`, `.lineLimit(1)`, `.fixedSize(horizontal: true, vertical: false)`.
  - Navigation bar: `.toolbarBackground(PoolPalette.abyssalBase.opacity(0.92), for: .navigationBar)` so scrolled cards never collide visually with top-leading `×` and top-trailing action icons.
- **`ContentView.swift`**:
  - Remove the floating `BetaWishPillButton` overlay (`lines 204–215`) so bottom-right content on Hub / Log / PR & CSS is 100% unobstructed. Keep feedback entry cleanly in `SettingsView`.
- **`SettingsView.swift`**:
  - In `swimmerBlueprintCard` 2×2 goal grid: allow `lineLimit(2)` with `minimumScaleFactor(0.85)`, `multilineTextAlignment(.leading)`, and fixed equal vertical height across the 2×2 tiles so `"提升配速与 SWOLF 效率"` (and long German/Spanish labels) render cleanly without `...`.
- **`PoolHubView.swift` & `SwimHabitGridCard.swift`**:
  - Track `@State private var didUserManuallyNavigatePeriod = false`.
  - On `sessions` change (e.g., right after importing 61 HealthKit swims), if `!didUserManuallyNavigatePeriod && periodSummary.sessionCount == 0`, automatically set `periodAnchorDate = sessions.first.startDate` so the user immediately sees their most recent active swimming period instead of an empty chart.
  - On `SwimHabitGridCard`, when `records.yearlyActiveDays == 0` and `let latest = sessions.first`, show a subtle contextual cue with the latest recorded swim month/year and tap action to view history.

## 4. Verification Plan
- Run `xcodegen generate` (if needed) + `xcodebuild test` for `LapPulseTests` on iOS Simulator (all existing tests + new unit tests for physical pool formatting, SWOLF outlier bounds `15`/`484`, imperial English Channel formatting, and period auto-anchoring).
- Verify all 5 `.lproj/Localizable.strings` pass `plutil -lint` and have matching keys.
