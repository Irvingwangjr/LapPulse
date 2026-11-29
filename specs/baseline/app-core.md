# Baseline Spec: LapPulse (`v1.0.0`)

- **Bundle ID**: `com.irvingwangjr.lappulse`
- **SKU**: `lappulse-ios-001`
- **Privacy Architecture**: 100% on-device SwiftData storage, zero sign-in, Data Not Collected (`PrivacyInfo.xcprivacy` + `ITSAppUsesNonExemptEncryption=NO`).
- **Monetization**: StoreKit 2 Freemium (up to 5 items free; Pro Monthly `com.irvingwangjr.lappulse.pro.monthly` + Pro Yearly `com.irvingwangjr.lappulse.pro.yearly` with free trial).
- **Mandatory Localization Standard**: Full cultural transcreation parity across `en`, `zh-Hans`, `ja`, `de`, `es` (both in-app `.lproj` and App Store `fastlane/metadata.json`).

## Swim Data Accuracy Rules
- **HealthKit laps**: Laps are built from `HKWorkoutEventType.lap` events only (one per pool length). `.segment` events (one per set) are used only when a workout has zero `.lap` events; otherwise they are ignored so distance/strokes are never double counted. Fallbacks when neither exists: per-distance-sample laps, then a single summary lap. Logic lives in the pure `SwimLapParser`.
- **Lap-level PRs** (fastest lap, best SWOLF overall & per stroke) are computed only for the swimmer's most common pool length (pool sessions bucketed at 0.1 m; ties → most recent session's pool) and exposed via `SwimPersonalRecords.lapRecordsPoolLengthMeters`. Open-water laps never feed lap PRs.
- **Best Avg Pace** (`bestAveragePacePer100Seconds`, string key `pr.best_avg_pace`) is the best whole-session active pace per 100 over sessions ≥ 100 m, across all pools and open water. It is not a fastest-100 split.

## Release Preflight
- `python3 scripts/preflight_audit.py --project LapPulse` must pass (strings key & format-specifier parity, metadata.json Apple limits, store-locale ↔ `.lproj` parity, banned copy, no third-party trademarks in keywords, `app.yaml` ↔ `metadata.json` sync). Runs in `ios-ci-qa.yml`.
