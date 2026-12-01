# Change Proposal: Swim Review (训练复盘) + Phase Goals & Weekly Plan (阶段目标与周计划)

- **Date**: 2026-12-01
- **Status**: Design approved for hand-off ("都一起做"). This PR contains **requirements + UI/UX only**; implementation is tracked in a follow-up issue.
- **Target**: LapPulse v1.2
- **Builds on**: #1 (`.lap`-only parsing, pool-aware PRs), #6 (v1.1 coach diagnostics, `NextSwimFocus`, open history / deep-analysis gating)
- **Mockups**: [`docs/design/2026-12-01-swim-review-and-plan/`](../../../docs/design/2026-12-01-swim-review-and-plan/) (HTML source + rendered PNGs)

## Why

Real usage today: after every swim, the owner pastes Apple Watch data into a general chatbot and asks "analyze this". The answers that are actually useful are always the same 8 things:

| What the chatbot said (real example) | Underlying capability | In app today (after v1.1) |
|---|---|---|
| "11/19: 9/10 · 11/6: 7/10 (成绩 8、技术 6)" | Transparent per-swim **score** split into performance vs technique | ❌ |
| "技术/混合训练…比较像调整状态的一天" | **Session type** (continuous / interval / technique) so scoring compares like with like | ⚠️ interval detection only |
| "1000m 真实成绩目前最好" | **vs best at the same distance**, same pool | ❌ (only whole-history best avg pace) |
| "Lap 配速和 SWOLF 仍没有达到 9/23 那种水平" | **vs best-technique swim** | ❌ |
| "最后 250m 还能明显加速" | **Phase split** (quarters) | ⚠️ inflection lap only |
| "心率付出的代价比较大 (161)" | **HR cost at the same pace** | ✅ (aerobic insight) — needs to surface in summary |
| "间歇游得很高效；没突破的是连续长游时维持高效泳姿" / "11/5 的效率 + 11/3 的稳定 + 11/6 的连续性" | **Multi-swim bottleneck diagnosis** + which past swim holds each best "ingredient" | ❌ |
| "连续 500~1000m 维持 9~9.5 划、Lap 1:55~2:00、SWOLF≤39" | **Phase goals** with measurable ranges + **a plan** to reach them | ⚠️ one next set only |

A colleague asked for "analysis + planning" in-app. Doing it on-device removes the copy-paste loop, keeps the 100 % local / Data-Not-Collected promise, and gives a reason to open the app *before* a swim (plan), not only after (log) — a stronger retention loop and Pro value.

## User Stories

1. **After a swim**, I open it and within 3 seconds see: what kind of swim it was, a score out of 10 (and why), and one sentence on what went well / what didn't.
2. I can see **how it compares** to my best swim at this distance, my best technique swim, and my recent average — with dates I can tap.
3. I can see **where in the swim** I sped up or faded (quarters), and whether my heart rate was higher than usual for this pace.
4. **Across swims**, the app tells me my current bottleneck in one sentence, and shows which past swim has my best efficiency, stability and continuity.
5. The app sets **2–3 measurable goals** for the next 4 weeks, derived from my own data (not generic tables), and I can edit them.
6. The app gives me **this week's 2–4 sessions** (warm-up / main set / cool-down with target pace, strokes, SWOLF), progressing week by week.
7. When a new Apple Watch swim syncs, the app **auto-checks** it against the planned session and the goals ("达成 2/3"), without me doing anything.
8. I can always see **how a score was computed** (no black box).

## What Changes (summary — details in [design.md](design.md))

1. **Swim Review card** (`SwimDetailView`) — replaces the top of the v1.1 Coach Diagnostics area:
   - Session-type chip, overall score + performance/technique sub-scores, one-line verdict.
   - 3 comparison rows (same-distance best, best-technique swim, 4-week average).
   - 4-quarter phase strip (pace / strokes / SWOLF) with accelerate / fade flags.
   - HR-cost line. Existing v1.1 insights remain below as "原因 / Why".
   - "Next swim" card becomes **"计划中的下一次" / plan-aware** when a plan exists.
   - Score explainer sheet.
2. **New 5th tab "Plan / 计划"**:
   - Bottleneck diagnosis hero + "best ingredients" (efficiency / stability / continuity → source swims).
   - Phase goals (2–3) with progress and last attempt.
   - This week's sessions with auto check-off; session detail sheet.
   - Recent 5 swims timeline with scores and one-line verdicts.
   - Plan setup sheet (sessions/week, target distance, CSS source) and goal editor.
3. **Hub**: compact "Today's plan" row (next planned session or "rest day").
4. **Engine** (pure, unit-testable, extends `SwimAnalyticsEngine`): session classifier, comparables, scoring, phase split, HR cost summary, bottleneck diagnosis, goal generator, plan generator, plan matcher.
5. **Data**: `SwimLap.startOffsetSeconds` (optional, from HealthKit event start) to recover rest gaps/blocks; persisted CSS in `SwimmerProfileStore`; SwiftData `SwimTrainingPhase` + `SwimPlannedSession`.
6. **Monetization**: score + verdict free on every swim; full review follows v1.1 `isDeepAnalysisUnlocked`; Plan tab: diagnosis headline + goals visible free, full weekly plan + auto check-off = Pro.
7. **ReviewPrompter**: only on "phase goal achieved" or "first full plan week completed".
8. **5-locale transcreation** for all new keys (en, zh-Hans, ja, de, es).

## Non-Goals

- No cloud LLM, no account, no data upload. (Optional on-device Foundation Models prose layer remains a later item.)
- No watchOS app / pushing workouts to the Watch (Apple's custom pool workouts API is a possible v1.3).
- No coach/athlete sharing, no social feed.
- No open-water plans (open-water swims are reviewed, but plans are pool-only in v1.2).
- No calendar/notification scheduling beyond an optional single "plan day" reminder (deferred unless trivial).

## Edge Cases (must be handled; see design.md §8 for exact behavior)

- < 3 comparable swims → scores show **"校准中 · 还需 N 次 / Calibrating · N more swims"** instead of a number.
- Mixed pool lengths → comparisons only within the same pool bucket (reuse `poolLengthBucket`).
- Swims without stroke counts (some third-party writers / manual) → technique score uses available sub-metrics only and says so.
- No heart rate → HR line hidden, technique score re-weighted.
- Manual swims → reviewed using segments as blocks; phase split hidden if < 8 laps.
- Lap-Fixer-edited swims → always use corrected laps (consistent with v1.1).
- Yards pools → all targets/sets expressed in yd and multiples of pool length.
- User swims on a non-planned day / swims something different → match to nearest unfinished session in the week only if type matches; otherwise "unplanned swim" (still counts toward goals).
- Phase expires with goals unmet → offer "repeat phase with same goals" or "regenerate".
- Old cached swims without `startOffsetSeconds` → block detection falls back to explicit rest laps; re-sync fills offsets.

## Acceptance Criteria

- All mockup screens implemented with the specified states (normal / calibrating / locked / empty / no-HR / yards).
- Engine functions are pure and covered by unit tests using fixtures that reproduce the owner's real examples (1000 m continuous best with negative split; technique/mixed day; interval day with low SWOLF).
- `TEST_PLAN.md` gains leaves for every new screen/state and stays 100 % automated.
- `python3 scripts/preflight_audit.py --project LapPulse` passes (key + format parity across 5 locales).
- No new permissions; `PrivacyInfo.xcprivacy` unchanged.

## Tasks

See [tasks.md](tasks.md) (implementation, to be executed by the implementing team via the follow-up issue).
