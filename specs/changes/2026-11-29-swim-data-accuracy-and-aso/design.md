# Design: Swim Data Accuracy & ASO Hygiene

## 1. HealthKit lap reconstruction

`HKWorkout.workoutEvents` for an Apple Watch pool swim contains:

| Event | Granularity | Metadata |
|---|---|---|
| `.lap` | one per pool length | `HKMetadataKeySwimmingStrokeStyle` |
| `.segment` | one per *set* (several lengths, between rests) | stroke style of the set |

Summing both double counts every set. Rule:

```
lapEvents = events.filter(.lap)
if lapEvents.isEmpty { lapEvents = events.filter(.segment) }
```

Rest between sets is not an event; `SwimAnalyticsEngine.analyze` already infers rest as `rawDuration - activeDuration`, so dropping segments does not lose rest information.

To make this testable without `HKWorkout` (which cannot be constructed with events in a unit test reliably), the logic lives in `SwimLapParser` and operates on:

- `SwimWorkoutEventInput { kind: .lap | .segment | .other, start, end, strokeStyleRaw }`
- `SwimQuantitySampleInput { start, end, value, strokeStyleRaw }` (strokes in count, distance in meters, HR in bpm)

The stroke-style mapping (`HKSwimmingStrokeStyle` → `SwimStrokeStyle`) is injected as a closure so the parser stays Foundation-only. Sample windowing (±1 s tolerance for strokes/distance, strict window for HR) is unchanged from the previous implementation.

## 2. Pool-length-aware lap records

Options considered:

1. **Normalize to 25 m** (e.g. 50 m SWOLF × ~0.52). Rejected: turn count, push-offs and yard vs metre make any single factor wrong for some swimmers, and a normalized "PR" is a number the swimmer never actually swam.
2. **Per pool length, expose the most common pool** ✅. Every displayed PR is a real lap the swimmer swam, directly comparable to their usual training. Simple and explainable; a caption ("Lap PRs · 25 m pool") states the scope.

Dominant pool = bucket (`round(poolLengthMeters × 10)`) with the most pool (non-open-water) sessions; tie → bucket of the most recent session. Records affected: `fastestLap*`, `bestSwolfOverall`, `bestSwolfStroke`, `bestSwolfSessionID`, `bestSwolfByStroke`. New field: `lapRecordsPoolLengthMeters: Double?`.

The Records view grades best SWOLF with `lapRecordsPoolLengthMeters` (falling back to the profile pool length) so the grade matches the pool the record came from.

## 3. "Fastest 100" → "Best Avg Pace"

The metric is the best whole-session active pace per 100 (≥ 100 m swum). Computing a true fastest-100 would need consecutive-lap windows that sum to exactly 100 m/yd, which breaks for 50 m vs 25 yd pools and multi-stroke sets. Renaming is honest and zero-risk:

- Fields: `bestAveragePacePer100Seconds`, `bestAveragePaceSessionID`, `bestAveragePaceDate`.
- Strings: `pr.fastest_100` removed, `pr.best_avg_pace` added (en "Best Avg Pace", zh-Hans "最佳平均配速", ja "ベスト平均ペース", de "Beste Ø-Pace", es "Mejor ritmo medio").

## 4. Preflight audit

`scripts/preflight_audit.py --project LapPulse` (Python 3 stdlib only):

1. Parse every `<project>/Resources/*.lproj/Localizable.strings` (handles comments, escapes); fail on parse errors / duplicate keys.
2. Key sets identical to `en.lproj`.
3. Per key, format specifiers must match `en` as a multiset of (position, conversion); `%d` and `%1$d` are equivalent (unnumbered args are numbered by order). `%%` ignored. `%@` vs `%d` mismatch fails.
4. `fastlane/metadata.json` lengths: name ≤ 30, subtitle ≤ 30, keywords ≤ 100, promotionalText ≤ 170, description ≤ 4000.
5. Banned terms (competitor bashing / trademarks) in strings, metadata.json and app.yaml; `garmin`/`佳明` banned in keyword fields only.

Exit code 1 on any failure.
