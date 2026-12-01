# Design: Swim Review + Phase Goals & Weekly Plan

Mockups (zh-Hans, iPhone 390×844 pt, OLED dark): `docs/design/2026-12-01-swim-review-and-plan/`

| # | File | Screen |
|---|---|---|
| 1 | `01-review-card.png` | Swim detail → Review card (scores, comparisons, quarters, HR cost) |
| 2 | `02-score-explainer.png` | Score explainer sheet |
| 3 | `03-plan-tab-diagnosis-goals.png` | Plan tab (top): bottleneck, ingredients, phase goals |
| 4 | `04-plan-tab-week-recent.png` | Plan tab (scrolled): this week + recent 5 swims |
| 5 | `05-session-detail-checkoff.png` | Planned session sheet, before / after auto check-off |
| 6 | `06-states.png` | Calibrating, Free-tier locked, Plan setup, Hub "today" row |

The HTML source (`mockups.html`) is the single source of truth for spacing/typography; PNGs are rendered from it.

---

## 1. Information Architecture

```text
TabBar (5)  Hub · Swims · Plan(NEW) · PRs & CSS · Settings
            (Plan inserted at index 2; icon "target"; accent PoolPalette.mintLane)

Hub
 └── NEW "今日计划 / Today" row (under latest-swim debrief) → opens Session sheet (#5)

SwimDetailView (sheet)
 ├── Hero telemetry (unchanged, free)
 ├── NEW ReviewCard  ......................... score row FREE, rest gated by isDeepAnalysisUnlocked
 │     ├── type chip · overall score · 成绩/技术 sub-scores · verdict
 │     ├── Comparisons (3 rows, tappable → opens that swim)
 │     ├── Quarter strip (4 cols)
 │     └── HR cost line
 ├── v1.1 CoachInsights (renamed section header "原因 / Why")
 ├── NextSwimFocus  → if active plan: "计划中的下一次" card linking to Session sheet
 └── … charts / splits (unchanged)

Plan tab (NEW, `PlanView`)
 ├── Header: phase name "第 2 / 4 周 · 连续性阶段" + ⋯ menu (Edit goals, Plan settings, Regenerate)
 ├── BottleneckCard (diagnosis sentence + 3 ingredient chips)
 ├── PhaseGoalsCard (2–3 goals, progress, last attempt)
 ├── ThisWeekCard (2–4 sessions, status dots) → SessionSheet
 ├── RecentSwimsCard (last 5: date · type · score · verdict) → SwimDetailView
 └── Empty / setup state → PlanSetupSheet
```

Placement rationale: review stays where the data is (detail sheet); everything forward-looking (goals, plan) lives in its own tab so the swimmer opens the app *before* swimming. This also keeps the interaction model domain-native (Guideline 4.3(a)).

## 2. Visual Language (reuse, do not invent)

- Backgrounds: `PoolPalette.abyssalBase` page, `abyssalCard` cards, hairline 0.5 pt borders. **No tinted card backgrounds.**
- Accent discipline: scores/progress use `aquaGlow`; "better than reference" = `mintLane`; "worse" = `coralAlert` text only; PR/best = `goldPR` dot.
- Numbers: `.monospacedDigit()`, SF Rounded for big score; sub-labels `.caption` at 54 % white.
- Score display: big `9` + small `/10`; half points shown as `8.5`.
- Card corner radius 22, inner padding 16, section spacing 14 (same as `prMedalWallCard`).
- Haptics: `.light` on chip/row tap; `.success` notification on goal achieved.

## 3. Screen Specs

### 3.1 ReviewCard (Swim detail) — mockup 01

| Zone | Content | Rules |
|---|---|---|
| Header | Type chip (`连续游` / `间歇` / `技术·混合` / `公开水域`) + date | Chip outline only, icon per type (`arrow.right`, `repeat`, `figure.pool.swim`, `water.waves`) |
| Score row | Overall `8.5/10` left; right: two mini bars `成绩 10` `技术 6.5` | Tap → Score explainer (#2). Calibrating → see §8 |
| Verdict | 1 sentence, max 2 lines (see §5.6 templates) | Bold first clause |
| Comparisons | Row × 3: label · reference date · delta value (pace / SWOLF / strokes) | Delta colored text; tap opens that swim; hide a row if no reference |
| Quarters | 4 equal columns: `0–250` `250–500` `500–750` `750–1000` (pool units); each: pace/100, strokes/len, SWOLF; flag pill on the column that triggered (`加速 ↑` mint / `掉速 ↓` coral) | Hidden for < 8 laps or technique type; for interval type, columns = reps instead of quarters (max 8, horizontal scroll) |
| HR cost | `同配速心率 161 · 比平时 +6 bpm` | Hidden if no HR or no comparable baseline |

Accessibility: card is one container with `accessibilityLabel` reading the verdict + score; each comparison row is a button.

### 3.2 Score Explainer sheet — mockup 02

`.presentationDetents([.medium, .large])`. Shows the exact formula inputs for this swim:
- 成绩分: today pace vs baseline (median of comparables) vs best → position on a 1–10 rail.
- 技术分: SWOLF, strokes/len, HR-at-pace sub-rails with weights (40/40/20, re-weighted when missing).
- "Compared with N similar swims (same type, same 25 m pool, 850–1150 m)" + list of those swims.

### 3.3 Plan tab — mockups 03 & 04

**BottleneckCard**
- Title `当前瓶颈`; sentence from §5.7 (e.g. `间歇游得很高效，连续长游还保持不住高效泳姿。`).
- 3 ingredient chips: `效率 11/5 · SWOLF 37`, `稳定 11/3 · 配速波动 1.8%`, `连续 11/6 · 1000m 不停`. Tap → swim.
- Footer line: `把三件事合在一起，就是下一个档次。`

**PhaseGoalsCard**
- Each goal row: metric name, target range (`9–9.5 划/趟`), progress ring (hits / required), last attempt value with ✓ / ✕ (`上次 9.35 ✓`).
- Goals are evaluated on the **target block** (continuous ≥ goal distance), not whole-swim averages.
- `编辑目标` opens GoalEditor (stepper per bound, reset to suggested).

**ThisWeekCard**
- Week header `第 2 周 / 共 4 周 · 11/30–12/6`, dots for each session (○ planned, ● done, ◐ partial, – skipped).
- Session row: name (`连续性 A`), main set summary (`4×250 @2:00 · 休 20s`), total distance, status. Tap → SessionSheet.

**RecentSwimsCard**
- 5 rows: `11/19 · 连续 1000m · 9` + one-line verdict (truncated 1 line). Tap → SwimDetailView.

### 3.4 SessionSheet — mockup 05

- Sections: 热身 / 技术 / 主项 / 放松 with distances in pool units; each main-set line shows target pace, strokes/len, SWOLF, rest.
- Footer: `开始前：先用 50m 找到 9 划的节奏` (cue from template).
- **After check-off** (auto, when a matching swim syncs): banner `已自动核对 · 12/2 游泳` + per-target result chips (`配速 1:58 ✓` `划数 9.6 ✕` `SWOLF 39 ✓`) + `查看这次复盘` button. Manual override in ⋯: `标记为已完成 / 跳过 / 改为其他训练`.

### 3.5 States — mockup 06

- **Calibrating**: score replaced by ring `2/3` + `再游 1 次同类训练即可评分`.
- **Free (locked)**: ReviewCard shows type chip + score + verdict; comparisons/quarters/HR blurred under v1.1 `lockedDeepAnalysisCard` style CTA. Plan tab: Bottleneck + goals visible; ThisWeek shows first session, rest blurred with `解锁完整周计划`.
- **Plan setup (first open)**: 3 questions — sessions/week (2/3/4), target continuous distance (500 / 1000 / 1500 / 2000 in pool units, preselected from history), CSS source (`根据我的记录估算` default / `我做过 400+200 测试`). CTA `生成我的 4 周计划`.
- **Empty (no swims)**: Plan tab shows illustration + `先同步或记录 3 次游泳，我们来找你的瓶颈` + Try demo.
- **Hub Today row**: `今天 · 连续性 A · 1,400m` or `今天休息 · 下次 周四`.

## 4. Navigation & Interaction

- Plan tab participates in the existing horizontal pager (`PoolTab` + `trackPoolTabProgress`). Add `case plan = 2` and shift others; update UI tests that index tabs.
- All sheets use stacked-sheet pattern from `SwimDetailView` (drag to dismiss, ✕ button).
- Deep links between Plan ↔ Swim detail ↔ Session sheet must not stack more than 2 sheets; tapping a swim inside SessionSheet replaces content (push), not a new sheet.

## 5. Engine Specification (pure Swift, no HealthKit/SwiftUI imports)

New file `LapPulse/Services/SwimReviewEngine.swift` + `SwimPlanEngine.swift`. All functions take `now: Date` and `[SwimSession]` explicitly for tests.

### 5.1 Blocks
`blocks(session) -> [SwimBlock]` — consecutive active laps with gap < 10 s (gap = next.startOffset − (this.startOffset + duration)) or separated by explicit rest laps. Without offsets, only explicit rest laps split. Manual multi-segment swims: one block per segment.

### 5.2 Session type
Evaluated in order:
1. `isOpenWater` → `.openWater`
2. ≥ 2 strokes each ≥ 20 % of distance, or kickboard ≥ 20 % → `.technique`
3. longest block ≥ 60 % of active distance and ≥ 400 m → `.continuous`
4. ≥ 3 blocks → `.interval`
5. else `.technique`

### 5.3 Comparables
Same type, same `poolLengthBucket`, primary stroke equal, distance (continuous: longest block; interval: total active) within ±15 %, last 120 days, excluding this swim and swims after it.

### 5.4 Scores (0–10, rounded half-up to 0.5)
`rail(x, baseline, best, lowerIsBetter)`: 5 at baseline, 9 at best, 10 at ≥ 1 % better than best, linearly down to 1 at baseline worsened by 10 %; clamp 1…10. If `best == baseline`, use ±3 % as the 9/1 anchors.
- **成绩 / Performance** = rail(active pace/100 of the scored block).
- **技术 / Technique** = 0.4·rail(avg SWOLF) + 0.4·rail(strokes/length) + 0.2·hrRail, where hrRail = 5 − (HR-at-pace delta / 3 bpm), clamped 1…10. Missing metric (no stroke counts → drop SWOLF and strokes/len; no HR → drop hrRail) → re-normalize remaining weights; if all missing → no technique score.
- **Overall** = mean(Performance, Technique) (or Performance only).
- Requires ≥ 3 comparables, else `.calibrating(needed: 3 − n)`.

### 5.5 Quarters & reps
Continuous: split the longest block into 4 by cumulative distance (lap granularity; first length excluded from pace "fade" baseline). Flags: `accelerate` if Q4 pace ≥ 2 % faster than mean(Q2, Q3); `fade` on first quarter ≥ 4 % slower than Q1. Interval: one column per block (max 8).

### 5.6 Verdict templates (pick first matching, fill numbers)
1. new best at distance → `review.verdict.best_distance` ("1000m 真实成绩目前最好，%1$@")
2. accelerate flag → appended clause `review.verdict.clause_accelerate` ("最后 %1$@ 还能明显加速")
3. technique sub-score ≤ performance − 2 → `review.verdict.efficiency_cost` ("成绩不错，但效率付出的代价偏大")
4. type technique → `review.verdict.technique_day` ("技术/混合训练，省划不错，更像调整状态的一天")
5. fade → `review.verdict.fade` ("从第 %1$@ 开始掉速 %2$d%%")
6. fallback → `review.verdict.steady`

### 5.7 Bottleneck diagnosis (last 42 days, pool swims, primary stroke)
Compute `shortEff` = median SWOLF of interval blocks ≤ 200 m; `longEff` = median SWOLF of continuous blocks ≥ 500 m; `longestBlock`; pace CV per continuous block; HR-at-pace trend.
Priority:
1. `continuityGap`: longEff − shortEff ≥ 3 (or pace gap ≥ 5 %)
2. `endurance`: longestBlock < targetDistance
3. `aerobicCost`: HR-at-pace +5 bpm vs previous 42 days
4. `plateau`: |ΔSWOLF| ≤ 1 over 4 weeks with ≥ 6 swims
5. `balanced`
Ingredients: best efficiency = min SWOLF block ≥ 200 m; best stability = lowest pace CV continuous block ≥ 400 m; best continuity = longest block (tie → faster).

### 5.8 Goal generator (2–3 goals, 4-week phase)
For target distance D (setup) and current bottleneck:
- Strokes/len range: `[round½(shortEffStrokes), +0.5]` (e.g. 9–9.5)
- Pace range: `[bestContinuousPace(D) × 0.97, bestContinuousPace(D)]` rounded to 5 s (e.g. 1:55–2:00)
- SWOLF ceiling: `round(longEffBest − 1)` (e.g. ≤ 39)
- `aerobicCost` bottleneck adds HR goal `同配速心率 ≤ baseline`.
A goal is **met** for a swim when the target block (≥ D × 0.5 continuous, or the matching main set) is inside the range; **achieved** after 2 met swims within the phase.

### 5.9 Plan generator
Templates (JSON in bundle, localized names), each with 4 progression weeks. Distances snap to pool-length multiples (yd supported).

| Bottleneck | Session A (main) | Session B | Session C (if 3–4/wk) |
|---|---|---|---|
| continuityGap | W1 6×200 → W2 4×250 → W3 3×400 → W4 2×500 @ goal pace, 20 s rest | Technique: 8×50 golf drill (target strokes) | Test: W2 600 / W4 D continuous |
| endurance | ladder 200-300-400-300-200 easy+ | 8×100 @ CSS | Long: 60 % → 100 % D |
| aerobicCost | 10×100 @ CSS + 8 s, 15 s rest | Easy aerobic 1.5 D | Drill + pull |
| plateau | 6×100 descend | 12×50 SWOLF set | Test D |
| balanced | 8×100 @ CSS | 4×200 negative split | Test D |
Warm-up 200–400 easy + 4×50 build; cool-down 100–200. Target pace references persisted CSS (else `bestContinuousPace × 0.97`).

### 5.10 Plan matcher
On sync, for each new pool swim within the active week: candidate = unfinished session with same type and total distance ±20 %, earliest first. Match → `completedWorkoutID`, compute per-target results from the main-set blocks. No match → "unplanned" (still evaluated against goals). Matching is idempotent and re-run after Lap Fixer edits.

## 6. Data Model

```swift
// SwimLap (Codable, persisted in customLapsJSON) — additive, optional
var startOffsetSeconds: Double?   // seconds from workout start; filled from HKWorkoutEvent.dateInterval.start

// SwimmerProfileStore (UserDefaults)
var cssPacePer100Seconds: Double?; var cssSource: CSSSource   // .tested / .estimated
var planSessionsPerWeek: Int      // 2...4
var planTargetDistanceMeters: Double

@Model final class SwimTrainingPhase {
    @Attribute(.unique) var phaseID: String
    var startDate: Date; var weeks: Int            // 4
    var bottleneckRaw: String
    var goalsJSON: Data                            // [SwimPhaseGoal]: metric, lower, upper, metCount, required(2)
    var isActive: Bool
}
@Model final class SwimPlannedSession {
    @Attribute(.unique) var sessionID: String
    var phaseID: String; var weekIndex: Int; var order: Int
    var templateID: String
    var completedWorkoutID: String?; var statusRaw: String   // planned/done/partial/skipped
    var resultJSON: Data?
}
```
Schema change is additive (new models + optional field) — no migration plan needed beyond lightweight migration; verify on a v1.1 store.

## 7. Monetization & Review Prompt

| Feature | Free | Pro |
|---|---|---|
| Type chip, overall score, verdict | ✅ all swims | ✅ |
| Comparisons, quarters, HR cost, score explainer | recent 5 swims (v1.1 rule) | ✅ |
| Bottleneck + ingredients, phase goals | ✅ | ✅ |
| Weekly plan | first session of week 1 | ✅ all + auto check-off |
| Edit goals / regenerate | – | ✅ |
Paywall bullets: add `paywall.bullet_plan`. `ReviewPrompter.trigger` only on (a) phase goal achieved, (b) first full week completed.

## 8. States & Edge Behaviors

| Condition | Behavior |
|---|---|
| comparables < 3 | `calibrating` ring + copy `review.calibrating` (%d more) |
| no stroke counts | technique sub-score from available metrics, footnote `review.no_strokes` |
| no HR | HR line hidden, weights re-normalized |
| < 8 laps or technique type | quarter strip hidden |
| open water | type chip `公开水域`; comparisons by distance only; no plan matching |
| yards pool | all distances/targets in yd; pace per 100 yd |
| phase finished | Plan header shows summary `达成 2/3 个目标` + `重复本阶段` / `生成下一阶段` |
| user deletes matched swim | session reverts to planned |
| no swims | Plan empty state with demo |
| demo mode | plan generated from `SampleSwimData`, labelled `示例计划` |

## 9. Localization

All copy is transcreated, not translated (LOCALIZATION_PLAYBOOK). Use positional specifiers for 2+ args. Glossary:

| Concept | en | zh-Hans | ja | de | es |
|---|---|---|---|---|---|
| Review | Swim Review | 训练复盘 | 振り返り | Analyse | Análisis |
| Performance score | Result | 成绩 | 記録 | Leistung | Resultado |
| Technique score | Technique | 技术 | 技術 | Technik | Técnica |
| Calibrating | Calibrating | 校准中 | 計測中 | Kalibrierung | Calibrando |
| Bottleneck | What's holding you back | 当前瓶颈 | いまの壁 | Dein Engpass | Tu cuello de botella |
| Phase goals | Block Goals | 阶段目标 | 今期の目標 | Block-Ziele | Metas del bloque |
| This week | This Week | 本周计划 | 今週のメニュー | Diese Woche | Esta semana |
| Continuous | Continuous | 连续游 | ロング | Durchgehend | Continuo |
| Interval | Intervals | 间歇 | インターバル | Intervalle | Series |
| Technique day | Technique | 技术·混合 | ドリル・ミックス | Technik-Mix | Técnica mixta |
| Accelerate / Fade | Built ↑ / Faded ↓ | 加速 ↑ / 掉速 ↓ | 加速 ↑ / 失速 ↓ | Zugelegt ↑ / Nachgelassen ↓ | Aceleró ↑ / Bajó ↓ |
| Plan tab | Plan | 计划 | メニュー | Plan | Plan |

Key namespaces: `review.*`, `plan.*`, `tab.plan`, `paywall.bullet_plan`. Full key list with en/zh-Hans drafts is in [copy.md](copy.md).

## 10. Test Plan Additions (to add to `TEST_PLAN.md` before coding)

- Unit: blocks (with/without offsets), type classifier, comparables filter, rail scoring anchors, calibrating threshold, quarter flags, bottleneck priority, goal ranges from fixtures, plan snapping to 25 m / 50 m / 25 yd, matcher idempotency & Lap-Fixer rerun.
- Fixtures reproducing owner's examples: 1000 m continuous 22:20 negative split (expect best-distance verdict + accelerate), technique/mixed day (expect technique verdict), interval day SWOLF 37.
- UI: Plan tab setup → plan generated; session sheet open/close; free-tier blur + paywall; review card → explainer; comparison row → opens swim.
- Visual QA: add `qa_review.png`, `qa_plan.png`, `qa_session.png` (zh-Hans + de long-copy check).
