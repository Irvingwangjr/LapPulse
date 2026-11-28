# Change Proposal: Apple Keynote Art Aesthetic, Lap Telemetry Slogans & Multi-Stroke Rich Swim Records (Build #7)

- **Date**: 2026-11-29
- **Status**: Approved by user
- **Target Build**: LapPulse v1.0.0 TestFlight Build #7

## Why
1. User approved the **Apple Keynote / Gallery-grade Art Aesthetic** ("苹果高雅风 · 专业 · art") with `LAP TELEMETRY / 水下性能遥测` and the 4 crisp headlines (`精准到每一划` / `看透你的配速曲线` / `四泳姿，全维拆解` / `下一趟，更快`), and asked to remove all geek/defensive/competitor-bashing phrasing (`闪退 / 零账号 / 无服务器 / $180`).
2. Real swimmers routinely swim mixed strokes within one workout (e.g., `200m Freestyle + 200m Breaststroke`), and want to enrich each session with Effort RPE (1–5), swim gear tags (fins, paddles, kickboard, pull buoy), and notes.

## What Changes
1. **Apple Art Visual System (`PoolTheme.swift`, `PoolHubView.swift`, `SwimOnboardingView.swift`, `SwimHabitGridCard.swift`)**:
   - Refined OLED Obsidian `#000000` → `#070B12` canvas, machined Titanium Obsidian `#0D1117` glass cards with `0.5pt` hairline top-specular borders, Apple system Glacial Cyan `#5AC8FA` + Sapphire `#0A84FF` + Champagne Titanium Gold `#E5C07B`, wider gallery-grade breathing room and Swiss-horology micro-tracked typography.
   - Sleek obsidian-glass `FloatingPoolTabBar` with subtle frosted titanium highlight pill.
2. **Multi-Stroke Sets + Rich Session Schema (`SwimModels.swift`, `HealthKitSwimService.swift`)**:
   - Backward-compatible SwiftData additions (`segmentsJSON`, `effortRPE`, `gearTagsCSV`) on `ManualSwimRecord` and `SwimWorkoutOverride`.
   - `ManualSwimSegment`, `SwimEffortLevel` (1–5), and `SwimGearTag` (6 gear tags).
   - Smart stroke-weighted lap generation so `200m Freestyle + 200m Breaststroke` lights up multi-stroke charts, breakdown bars, and Share Cards automatically.
3. **Redesigned Art-Grade `ManualSwimFormView` + Enriched `SwimLogListView`, `SwimDetailView`, `LapFixerSheet`**:
   - Multi-set builder with live proportional stroke ribbon, 1-tap workout templates (`200自+200蛙`, `4×100 IM`, `1000m Free`), quick distance pills, CoreHaptics ticks, RPE 1–5 selector, and Gear tags.
   - Multi-stroke proportional bar & stroke summary inside `SwimLogListView` rows, plus RPE/Gear display in `SwimDetailView` and editing in `LapFixerSheet`.
4. **Consumer-First 5-Locale Copy Overhaul**:
   - `LAP TELEMETRY` / 4 crisp Keynote lines + positive aspirational messaging across all 5 locales (`en`, `zh-Hans`, `ja`, `de`, `es`), zero mentions of crashes, servers, accounts, or competitor pricing.
