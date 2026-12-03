---
platform: tiktok
locale: en-US
title: "My watch said 1,950. I swam 2,000."
target_seconds: 15
release_tag: mkt-2026-12-03-missed-laps
ai_person: false              # hook is self-filmed by the owner (real swim, real numbers)
tiktok_ai_label: false
claims:
  - lap_fixer_add_missed_length
  - lap_fixer_totals_update
  - lap_fixer_non_destructive
  - apple_watch_workout_app
cta: "Search LapPulse on the App Store"
captions:
  - {t: [0.0, 2.8], y: 0.18, text: "My watch: 1,950 m."}
  - {t: [0.6, 2.8], y: 0.26, text: "Me: I swam 2,000."}
  - {t: [2.8, 4.2], y: 0.20, text: "Glided past the wall? It happens."}
  - {t: [4.2, 9.5], y: 0.20, text: "Tap +1 Length for each missed length."}
  - {t: [9.5, 12.5], y: 0.20, text: "2,000 m. Weekly total & PRs updated."}
  - {t: [10.5, 12.5], y: 0.28, text: "Apple Health original untouched."}
  - {t: [12.5, 15.0], y: 0.60, text: "LapPulse · Search it on the App Store"}
shots:
  - {id: hook,    t: [0, 2.8],    source: self_filmed, note: "poolside, wet, look at wrist then camera; real Apple Watch showing 1,950 m"}
  - {id: bridge,  t: [2.8, 4.2],  source: self_filmed, note: "shrug, pick up phone"}
  - {id: fix,     t: [4.2, 9.5],  source: simulator, scenario: lapfix_1950, shows_ui: true, note: "open swim → Fix Laps & Strokes → tap +1 Length twice → Save"}
  - {id: result,  t: [9.5, 12.5], source: simulator, scenario: lapfix_1950, shows_ui: true, note: "swim detail shows 2,000 m; cut to Pool Hub weekly total"}
  - {id: cta,     t: [12.5, 15],  source: template}
---

## Idea
Apple Watch occasionally misses a length (long glide, open turn). Apple Health can't edit laps; LapPulse lets you add it back in seconds without touching the original data.

## Beat sheet
| t | Picture | On-screen text | Audio |
|---|---|---|---|
| 0–2.8 s | Owner at the wall, glances at watch, deadpan to camera | "My watch: 1,950 m." / "Me: I swam 2,000." | trending sound or ambient pool |
| 2.8–4.2 s | Shrug, reaches for phone | "Glided past the wall? It happens." | |
| 4.2–9.5 s | Simulator recording: open the 1,950 m swim → Fix Laps & Strokes → tap **+1 Length**, tap again → Save | "Tap +1 Length for each missed length." | two soft taps SFX |
| 9.5–12.5 s | Detail now shows 2,000 m, then Pool Hub weekly total | "2,000 m. Weekly total & PRs updated." / "Apple Health original untouched." | |
| 12.5–15 s | End card: app icon + wordmark | "LapPulse · Search it on the App Store" | |

## Product truth check
- `lap_fixer_add_missed_length`: two separate taps are shown (one per length), then Save. No auto-detection badge. Pace and SWOLF on screen stay as the app computes them (they barely move) and are **not** called out as improved.
- `lap_fixer_totals_update`: only distance, weekly total and PR-eligibility are highlighted.
- `lap_fixer_non_destructive`: "Apple Health original untouched" — LapPulse never writes to Health.
- `apple_watch_workout_app`: the watch is using Apple's built-in Workout app.
- All app frames come from the `lapfix_1950` simulator scenario (25 m pool, 78 lengths, 1,950 m). Until that scenario exists (PR 2), record on device from a real swim; no "(Sample)" labels on screen.

## Posting
- Caption: "Apple Watch missed a length? Add it back in 2 taps. #applewatch #swimming #swimtok"
- Pinned comment: "LapPulse is on the App Store — iPhone + Apple Watch."
- Account: US account, posted from a US network (one market per account).
