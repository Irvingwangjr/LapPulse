# Change Proposal: LapPulse Kinetic Splash, Cal AI Swimmer Onboarding & Tactile Visual Redesign

- **Date**: 2026-11-29
- **Status**: Approved by user (quantity-limit monetization, no onboarding paywall)
- **Target Build**: LapPulse v1.0.0 TestFlight Build #5

## Why
First real-device TestFlight feedback highlighted four concrete experience gaps compared to flagship fitness apps and `SubPulse`:
1. No branded cold-start splash / onboarding experience.
2. Visual hierarchy felt flat/generic system-SwiftUI rather than a premium athletic swim analyzer.
3. Missing horizontal swipe tab switching, translucent finger-tracking floating pill tab bar, and rich `CoreHaptics` tactile feedback.
4. No Cal AI-style personalized onboarding questionnaire to calibrate pool length, primary stroke, device source, pace level, monthly goal, and target SWOLF.

## What Changes
1. **Design System & Haptics (`PoolTheme.swift` → upgraded tactile system)**:
   - `PoolTab` enum + `PoolMotion` spring tokens (`snappy`, `bouncy`, `gentle`).
   - `PoolHaptics` + `KineticHapticEngine` (`CoreHaptics` `CHHapticEngine` with UIKit fallbacks) for typewriter ticks, ruler ratchet ticks, selection, success, impact, and swipe-to-delete thresholds.
   - `FloatingPoolTabBar` with live `.page` horizontal swipe tracking (`trackPoolTabProgress`), drag scrubbing, bouncy capsule highlight, and `.sensoryFeedback(.selection)`.
   - `PoolAuroraBackdrop` (dynamic dark-ocean athletic canvas shifting subtly by active tab), `PoolGlassCardModifier` (depth borders, subtle top-edge sheen, scroll parallax `poolScrollMotion()`), `BouncyButtonStyle`, `PulseDotView`, `SwipeToDeleteCard`, and `CollapsingPoolTopBar`.
2. **Swimmer Profile Persistence (`SwimProfile.swift`)**:
   - Local `@AppStorage`-backed `SwimmerProfile` (device, primary goal, favorite stroke, preferred pool length, skill tier, weekly sessions, monthly distance goal, calculated target 100m pace & target SWOLF zone). 100% on-device (`Data Not Collected`).
3. **Cal AI Swimmer Onboarding (`SwimOnboardingView.swift`)**:
   - **Step 0**: Kinetic Splash screen (breathing aquatic aura + single-line `CoreHaptics` typewriter cycling 4 swimmer value hooks).
   - **Step 1**: Watch / Device selector (Apple Watch, Garmin via Apple Health, Pool Clock / Manual, COROS / Suunto).
   - **Step 2**: Primary Swim Goal selector (Fitness & Burn, Faster Pace & SWOLF, Triathlon & Open Water, Consistent Weekly Habit).
   - **Step 3**: Favorite Stroke + Home Pool Length (`25m` / `50m` / `25yd` — syncs global `SwimUnitSystem`).
   - **Step 4**: Skill Level + **Cal AI Tactile Ratchet Distance Ruler** (horizontal scrollable/draggable ruler firing crisp `CoreHaptics` ticks every 500m/yd) + weekly session picker.
   - **Step 5**: Cal AI "Generating Your Personal Swim Plan..." animated ring (0% → 100% with staggered haptic checkmarks) → Personalized Swimmer Blueprint Card (Monthly Goal, Weekly Goal, Target 100m Pace, Target SWOLF Zone) → Connect Apple Health or Explore 6 Realistic Sample Swims (directly into main UI; monetization remains cleanly on the 5-swim free limit).
4. **Full Main UI Visual Redesign & Haptics**:
   - `ContentView`: Full-screen `.page` swipeable `TabView` + `FloatingPoolTabBar` + onboarding gate + replay support.
   - `PoolHubView`: Rich dark-first aquatic athletic aesthetic, upgraded hero card with animated ring + personalized target SWOLF comparison + profile badge, refined calendar heatmap & weekly bars, collapsing top bar, scroll motion, haptics on every control.
   - `SwimLogListView`: Tactile glass rows, bouncy stroke filter pills with haptic ticks, `SwipeToDeleteCard` on manual swim records, crisp lock states for sessions beyond the 5-swim free limit.
   - `RecordsAndTrendsView`: Upgraded PR medal tiles with glow accents, refined English Channel visual bar, haptic stroke toggles & CSS steppers.
   - `SwimDetailView`, `LapFixerSheet`, `SettingsView`: Polished dark-aqua styling, haptics on Lap Fixer +/-/save/reset, and "Swimmer Profile / Replay Onboarding" controls in Settings.
5. **5-Locale Transcreation**:
   - Complete parity across `en`, `zh-Hans`, `ja`, `de`, `es` verified by `preflight_audit.py` + `plutil -lint`.

## Non-Goals
- No account registration, cloud backend, or telemetry (`Data Not Collected` strictly preserved).
- No onboarding paywall (monetization stays on the 5-swim free limit).
- No watchOS target.
