# Design: Marketing Content Pipeline

## Flow
```
local machine                                   GitHub
─────────────                                   ──────────────────────────────────────────
write marketing/<platform>/<slug>/script.md
generate clips (Seedance CLI) + edit → final.mp4
scripts/marketing_publish.sh <platform> <slug> final.mp4
  1. lint script locally                         
  2. push branch marketing/<slug>         ───→  branch
  3. gh release create mkt-<slug> --draft ───→  draft Release (video archive, private to collaborators)
     gh release upload … final.mp4
  4. gh workflow run marketing-review     ───→  marketing-review.yml (ubuntu):
                                                  download asset → marketing_review.py review
                                                  → artifact "marketing-review-<slug>"
  5. gh run watch; gh run download        ←───
  6. commit review/ (owner identity), push ───→  PR (all required checks run on owner's commit)
  7. gh pr create (if missing)
                                                 reviewer (human / Claude) reads review/ + script.md
                                                 merge = approved to post → results.md after 48 h
```

## script.md front matter (schema)
```yaml
platform: tiktok            # tiktok | reels | shorts
locale: en-US               # one market per account
title: "Missed laps"
target_seconds: 15          # hard max 60, recommended 12–20
release_tag: mkt-2026-12-03-missed-laps
ai_person: false            # any AI-generated human on screen?
tiktok_ai_label: false      # must be true when any shot is AI-generated
claims: [lap_fixer_add_missed_length, lap_fixer_totals_update]
cta: "Search LapPulse on the App Store"
captions:                   # every on-screen text
  - {t: [0.0, 2.5], y: 0.18, text: "My watch: 1,950 m."}
shots:
  - {id: hook, t: [0, 3], source: self_filmed}   # self_filmed | seedance | simulator | template
  - {id: fix,  t: [3, 10], source: simulator, scenario: lapfix_1950}
```
`y` is the vertical centre of the caption as a fraction of frame height.

## Lint rules (`marketing_review.py lint`)
| Rule | Fail condition |
|---|---|
| claims exist | id not in `claims.yml` |
| claim evidence | evidence file missing, `::symbol` not found, or test `func name(` not found |
| banned copy | any `banned.yml` pattern matches body or captions |
| safe zone | caption `y` < 0.12 or > 0.72 |
| length | `target_seconds` > 60 (fail) or > 30 (warn) |
| CTA | empty `cta` |
| AI disclosure | any `seedance` shot or `ai_person` and `tiktok_ai_label` not true |
| AI first person | `ai_person: true` and a caption matches `\b(I|I'm|my|me)\b` / `我` |
| UI truth | a shot showing app UI (`shows_ui: true`) whose source is not `simulator` |

## Review outputs (`marketing_review.py review`)
`review/contact.jpg` (1 fps tiles), `review/hook.jpg` (0–3 s every 0.25 s), `review/key_XX.jpg` (scene cuts, max 10), `review/safezone.jpg` (TikTok UI zones on 3 frames), `review/meta.json`, `review/report.md`.
Video checks: 9:16 within 1 %, height ≥ 1280, duration ≤ 60 s and within ±2 s of target (warn), clipping (`max_volume` > −0.1 dB, warn), near-silence (`mean_volume` < −40 dB, warn).

TikTok safe zones used (fractions of 1080×1920): top 0–0.085, bottom 0.75–1.0, right x 0.87–1.0 for y 0.35–0.85.

## Storage
| Artifact | Where | Why |
|---|---|---|
| final.mp4 | draft GitHub Release `mkt-<slug>` | free, permanent, 2 GB/file, not in repo size, private while draft |
| review bundle | workflow artifact → committed to `review/` | 1–3 MB, reviewable in PR |
| intermediate clips | owner's machine (temporary) | PR 2 may move to Actions artifacts |
