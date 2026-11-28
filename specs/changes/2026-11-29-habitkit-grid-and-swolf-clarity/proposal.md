# Change Proposal: HabitKit-Style Swim Check-In Grid & Plain-Language SWOLF Clarity (Build #6)

- **Date**: 2026-11-29
- **Status**: Approved ("go")
- **Target Build**: LapPulse v1.0.0 TestFlight Build #6

## Why
1. Swimmers love HabitKit's dark-mode glowing contribution matrix for building daily/weekly consistency and sharing annual progress — far more rewarding than a plain 30-day numbered calendar.
2. Real user testing revealed that casual swimmers do not immediately know whether a SWOLF number (e.g. `38`) is good or bad, or whether higher vs lower is better.

## What Changes
1. **`SwimHabitGridCard.swift`**: HabitKit-inspired glowing 17-week (119-day) dark-ocean contribution grid directly in `PoolHubView` (zero horizontal gesture conflict with `.page` TabView), 4 intensity tiers + PR golden rim + Today halo, tappable day inspector with CoreHaptics feedback, HabitKit rounded-square Today Check-In `✓ / +` button, full-year 52-week modal sheet, and 4:5 shareable Annual Swim Grid card (`ImageRenderer @3x`).
2. **`SwolfExplainerView.swift`**: Visual 3-second SWOLF explainer sheet (`Swim + Golf · Lower is Better ↓`, `[25s] + [15 strokes] = 40` visual equation, live spectrum gauge marking the swimmer's own SWOLF tier) + reusable `SwolfVisualGauge` bar.
3. **App-wide SWOLF clarity**: Tappable `SWOLF xx ↓ · Grade` badges in `PoolHubView`, `RecordsAndTrendsView`, `SwimOnboardingView`, and `SwimDetailView`.
4. **5-Locale Transcreation**: Full key parity across `en`, `zh-Hans`, `ja`, `de`, `es`.
