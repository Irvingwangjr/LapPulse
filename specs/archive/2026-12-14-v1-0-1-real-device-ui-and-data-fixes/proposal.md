# Proposal: LapPulse v1.0.1 Real-Device UI & Telemetry Accuracy Polish

## Why
Testing `LapPulse 1.0 (Build 21)` on a physical iPhone with 61 real Apple HealthKit swimming sessions revealed 8 concrete UI truncation, overlay occlusion, unit-conversion, and SWOLF outlier bugs that do not surface with synthetic 6-session demo data:
1. Session list card subtitles collapse into unreadable ellipses (`自... · ... · 54... · 3...`).
2. Standard metric pools (`25m` / `50m`) and goals get naively multiplied into fractional yards (`27.3 yd`, `54.7 yd`, `13,123 yd`), and the English Channel milestone mixes `yd`, `50m`, and `33.8 km` in the same sentence.
3. Three-digit SWOLF values (`SW 117`, `SW 127`) wrap onto two lines in `SwimDetailView` lap splits.
4. The floating bottom-right `BetaWishPillButton` (`✨ 许愿`) occludes CSS calculator pace zones and session rows across tabs.
5. Scrolled content in `SwimDetailView` visually collides under transparent top toolbar buttons.
6. The 2-column primary goal picker in `SettingsView` truncates Chinese labels (`提升配速与 SWOL...`).
7. Syncing historical HealthKit workouts whose latest swim is in a prior year/month leaves the Hub trend chart empty and the habit grid all-blank (`今年已游 0 天`).
8. Unpaused poolside rest laps (`SWOLF 484`) and sensor glitches (`SWOLF 15`) pollute best SWOLF PRs and quarter-4 fatigue drift (`+108.2`).

## What Changes
1. **Readable Session Log Card Layout (`SwimLogListView.swift`)**:
   - Combine metadata into a clean single `Text` with tail truncation and higher layout priority (`stroke · date · pool`), removing horizontal squeezing across 4 separate text columns.
2. **Physical Pool Lengths & Consistent Metric/Imperial Units (`SwimModels.swift`, `SwimProfile.swift`, `RecordsAndTrendsView.swift`, 5× `Localizable.strings`)**:
   - Preserve exact physical pool dimensions in `formatShortPoolLength(_:)`: standard `25m` → `"25 m"`, `50m` → `"50 m"`, `25yd` (`22.86m`) → `"25 yd"` (never `27.3 yd` / `54.7 yd`).
   - Round default monthly/weekly goals cleanly in the active unit system (`12,000 yd` / `12,000 m`) instead of `13,123 yd`.
   - Split English Channel milestone copy cleanly by unit system (`50m` + `33.8 km` for metric; `50yd` + `21.0 mi` for imperial) across all 5 locales.
3. **Single-Line Lap Split SWOLF (`SwimDetailView.swift`)**:
   - Widen SWOLF column (`minWidth: 60`), enforce `.lineLimit(1)` + `.fixedSize(horizontal: true, vertical: false)`.
4. **Remove Floating Wish Pill Occlusion (`ContentView.swift`)**:
   - Remove the persistent floating `BetaWishPillButton` overlay so it never covers CSS paces or list cards; keep `LapFeedbackSheet` cleanly accessible in `SettingsView` (already present).
5. **Scroll-Edge Toolbar Scrim (`SwimDetailView.swift`)**:
   - Apply translucent dark navigation bar background (`.toolbarBackground(PoolPalette.abyssalBase.opacity(0.92), for: .navigationBar)`) so scrolled cards tuck cleanly beneath toolbar icons.
6. **Non-Truncating Settings Goal Pills (`SettingsView.swift`, `SwimProfile.swift`, 5× `Localizable.strings`)**:
   - Use concise goal chip titles / allow clean 2-line layout with comfortable padding so all 4 primary goals display untruncated across `en / zh-Hans / ja / de / es`.
7. **Auto-Focus Latest Active Period After Historical Sync (`PoolHubView.swift`, `SwimHabitGridCard.swift`)**:
   - When real/synced workouts exist but the current period has 0 sessions, automatically snap `periodAnchorDate` to `sessions.first!.startDate` (with an easy tap back to today) and show a clear "Latest activity: YYYY-MM" jump cue on the habit grid when current year count is 0.
8. **Physically Plausible SWOLF Outlier Filtering (`SwimAnalyticsEngine.swift`, `LapPulseTests`)**:
   - Add pool-length-aware valid SWOLF bounds (e.g., 25m/25yd: `22...160`; 50m: `45...240`) so unpaused wall-rest laps (`484`) and sensor glitches (`15`) are excluded from Best SWOLF PRs, session averages, and fatigue drift diagnostics.

## Non-Goals
- Do **not** withdraw `LapPulse 1.0 (Build 21)` from App Store Review; these fixes target `v1.0.1` cleanly via PR.
- No SwiftData schema migrations, no StoreKit product ID changes, no Privacy Manifest changes.

## Impact & Risks
- **Low Risk**: Pure UI layout, unit formatting, and analytics sanity bounds; zero data migration.
- **Test Coverage**: Extend `LapPulseTests` with unit tests covering `formatShortPoolLength`, unit-consistent goal defaults, pool-aware SWOLF outlier bounds (rejecting `15` and `484`), and auto-period anchoring.
