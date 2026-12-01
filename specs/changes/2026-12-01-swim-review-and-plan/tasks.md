# Tasks: Swim Review + Phase Goals & Weekly Plan (implementation — tracked in follow-up issue)

## 0. Design hand-off (this PR)
- [x] Requirements & user stories (`proposal.md`)
- [x] UX, engine rules, data model, gating, states (`design.md`)
- [x] Copy deck en / zh-Hans (`copy.md`)
- [x] Mockups HTML + PNG (`docs/design/2026-12-01-swim-review-and-plan/`)

## 1. Data
- [ ] `SwimLap.startOffsetSeconds` (optional) + fill in `SwimLapParser` / HealthKit mapping; keep `customLapsJSON` backward compatible
- [ ] Persist CSS (`cssPacePer100Seconds`, `cssSource`) and plan prefs in `SwimmerProfileStore`; CSS calculator saves result
- [ ] SwiftData `SwimTrainingPhase`, `SwimPlannedSession`; verify lightweight migration from a v1.1 store

## 2. Engine (pure, unit-tested)
- [ ] `SwimReviewEngine`: blocks, session type, comparables, scores (rail), quarters/reps, HR cost, verdict selection
- [ ] `SwimPlanEngine`: bottleneck + ingredients, goal generator, plan templates (bundle JSON), pool-length snapping, matcher
- [ ] Fixtures for owner's real examples (design.md §10)

## 3. UI
- [ ] `ReviewCard` + `ScoreExplainerSheet` in `SwimDetailView` (free/locked split per design §7)
- [ ] `PoolTab.plan` + `PlanView` (Bottleneck, Goals, This Week, Recent) + pager/tab pill update
- [ ] `SessionSheet` (before/after check-off, manual override), `PlanSetupSheet`, `GoalEditorSheet`
- [ ] Hub "Today" row; NextSwimFocus → plan-aware card
- [ ] Paywall bullet; `ReviewPrompter` on goal achieved / first full week

## 4. Localization & QA
- [ ] All `review.*` / `plan.*` keys transcreated in en, zh-Hans, ja, de, es; `preflight_audit.py` green
- [ ] `TEST_PLAN.md` leaves added first; unit + UI tests; `sim_visual_qa.sh` new screens (zh-Hans + de)
- [ ] Update `specs/baseline/app-core.md` with review/plan rules
