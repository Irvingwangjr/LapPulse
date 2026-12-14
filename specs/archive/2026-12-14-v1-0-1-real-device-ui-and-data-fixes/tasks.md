# Tasks: LapPulse v1.0.1 Real-Device UI & Telemetry Accuracy Polish

- [x] 1. Fix physical pool length formatting (`25 m`, `50 m`, `25 yd` — no `27.3 yd`) in `SwimModels.swift` and unit-clean goal defaults in `SwimProfile.swift` / `SwimOnboardingView.swift`.
- [x] 2. Localize English Channel milestone for both metric (`50m` / `33.8 km`) and imperial (`50 yd` / `21.0 mi`) in `RecordsAndTrendsView.swift` and all 5 `.lproj/Localizable.strings`.
- [x] 3. Add pool-length-aware valid SWOLF bounds (`validSwolfRange`) across `SwimAnalyticsEngine.swift` (`analyze`, `computeRecords`, `analyzeLiteSwolf`, fatigue drift) to reject `15` and `484` outliers.
- [x] 4. Fix `SwimLogListView.swift` session row subtitle squeezing (`自... · ... · 54... · 3...`) with clean single-text formatting, layout priorities, and normalized multi-stroke bar widths.
- [x] 5. Fix `SwimDetailView.swift` 3-digit `SW 117` wrapping and add scroll-edge dark `.toolbarBackground` to prevent top icon/text collision.
- [x] 6. Remove floating `BetaWishPillButton` overlay in `ContentView.swift` (keeping feedback cleanly in `SettingsView`) and fix 2×2 goal pill truncation in `SettingsView.swift`.
- [x] 7. Auto-anchor `PoolHubView` to the latest active swim period after historical HealthKit sync when current period is empty, and add historical jump cue on `SwimHabitGridCard`.
- [x] 8. Add unit tests in `LapPulseTests`, run `plutil -lint` on all 5 localization files, run full `xcodebuild test`, bump version to `1.0.1`, sync baseline/archive spec, and open PR to `Irvingwangjr/LapPulse`.
