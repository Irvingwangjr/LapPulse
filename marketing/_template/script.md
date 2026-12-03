---
# Copy this folder to marketing/<platform>/<YYYY-MM-DD-slug>/ and fill in.
# Schema & rules: MARKETING_PLAYBOOK.md · checked by `python3 scripts/marketing_review.py lint`.
platform: tiktok              # tiktok | reels | shorts
locale: en-US                 # one market per account
title: "Short working title"
target_seconds: 15            # recommended 12–20, warn > 30, fail > 60
release_tag: mkt-YYYY-MM-DD-slug
ai_person: false              # true if any AI-generated human appears
tiktok_ai_label: false        # must be true if ai_person or any `seedance` shot
claims: []                    # ids from marketing/claims.yml — every product statement needs one
cta: "Search LapPulse on the App Store"
captions:                     # ALL on-screen text; y = vertical centre (0 top … 1 bottom), safe 0.12–0.72
  - {t: [0.0, 2.5], y: 0.20, text: "Hook in the first second"}
shots:                        # source: self_filmed | seedance | simulator | template | stock
  - {id: hook, t: [0, 3], source: self_filmed}
  - {id: demo, t: [3, 11], source: simulator, scenario: TODO, shows_ui: true}
  - {id: cta,  t: [11, 15], source: template}
---

## Idea
One sentence: the single pain point this video answers.

## Beat sheet
| t | Picture | On-screen text | Audio |
|---|---|---|---|
| 0–1 s | | | |

## Product truth check
For each claim used, restate its caveats from `marketing/claims.yml` and how the footage respects them.

## Posting
- Caption:
- Hashtags:
- Pinned comment:
