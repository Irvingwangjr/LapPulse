# Marketing Content Playbook (Short-Form Video)

> **Golden Rule**: every frame and caption must be something the shipping app actually does. Marketing that overpromises turns into 1★ "false advertising" reviews and TikTok/FTC takedowns faster than it turns into installs.
>
> Enforced by `python3 scripts/marketing_review.py lint` (every PR touching `marketing/`) and `review` (frame extraction via `scripts/marketing_publish.sh`).

## 1. Format
| Rule | Value |
|---|---|
| Aspect / size | 9:16, 1080×1920 (min height 1280) |
| Length | **12–20 s** recommended · warn > 30 s · fail > 60 s |
| Messages per video | **one** pain point → one fix → one result |
| Hook | readable in the **first second**: a number, a contradiction, or a question (e.g. "My watch: 1,950 m. Me: I swam 2,000.") |
| Captions | centre between **12 % and 72 %** of frame height; one line per beat; never repeat the same fact twice |
| TikTok UI zones (keep clear) | top 0–8.5 %, bottom 75–100 %, right 87–100 % between 35–85 % height |
| Xiaohongshu UI zones (keep clear) | top 0–10 %, bottom 73–100 %, right 85–100 % between 42–85 % height (caption `y ∈ [0.12, 0.70]`) |
| CTA | "Search LapPulse on the App Store" in the last 2–3 s, repeated in caption + pinned comment |

## 2. Product truth (hard rules)
1. **App UI footage = real simulator/device recording only** (`source: simulator`, `shows_ui: true`). Never draw, mock, or AI-generate app screens or numbers.
2. Every product statement maps to a claim id in `marketing/claims.yml`, which points at code and tests. New claim → add evidence first.
3. Respect each claim's `caveats`. Example: adding a missed length is **one tap per length**, the app does **not** detect missing laps, and pace/SWOLF stay about the same after adding a length.
4. No demo artefacts on screen ("Sample", placeholder names, impossible dates).
5. Numbers must be internally consistent across the cut (the swim you fix is the swim you show afterwards).

## 3. Tone, trademarks, disparagement
- Do not blame Apple Watch or Apple Health. Frame misses as normal ("glided past the wall? it happens").
- No competitor bashing (crash, buggy, …) and **no third-party trademarks** (Garmin, Strava, COROS, …) — same policy as App Store metadata (`banned.yml`).
- No absolute accuracy claims ("100 % accurate", "never misses") and no medical claims.

## 4. AI-generated footage
- Allowed for atmosphere (pool, swimmer B-roll) via Seedance, with `tiktok_ai_label: true` → turn on TikTok's "AI-generated content" label when posting.
- An AI-generated person must **not speak or caption in first person** ("I swam…") — that is a fabricated testimonial (FTC fake-review rule risk). Use third person or film yourself.
- Use a personal Ark/BytePlus account and key for generation (AGENTS.md §1 — never company accounts, credits or internal tools).

## 5. Markets & accounts
One account per market and language (`locale` in front matter). Post from that market's network; do not mix English cuts on a Chinese-region account. The app is not sold in mainland China.

## 6. Workflow
```
cp -r marketing/_template marketing/<platform>/<YYYY-MM-DD-slug>    # write script.md (tiktok|reels|shorts|xiaohongshu)
python3 scripts/marketing_review.py lint marketing/<platform>/<slug>/script.md
# One-shot local recording (real simulator UI) + composition + draft release + CI review + PR:
scripts/marketing_produce.sh <platform> <slug> [--hook-clip hook.mp4] [--local]
```
- Autonomous loop: open an Issue with labels `marketing-video` + `agent:ready` (or `agent:auto-merge`). `ci-dev` produces the cut and opens a PR with `review/` frames; `ci-reviewer` visually inspects `safezone.jpg`, `hook.jpg`, `contact.jpg`, and `key_*.jpg`, requesting up to 3 automatic re-cut rounds until `APPROVE`.
- Videos live only in the **draft GitHub Release** `mkt-<slug>` (collaborators only). Git holds `script.md` + `review/` (1–3 MB).
- Reviewer (human or Claude) reads `review/report.md`, `contact.jpg`, `hook.jpg`, keyframes and `safezone.jpg`, and checks every on-screen number against `claims.yml` caveats.
- **Merge = approved to post.** After posting, publish the draft release (optional) and add `results.md` after 48 h.

## 7. Results loop (`results.md`)
Record: post URL, posting time & market, views, **2-second retention**, average watch time / %, completion %, profile visits, App Store installs from the campaign link (App Store Connect campaign `ct=`), notes on what to change. Judge hooks by 2-second retention and average watch %, not raw views (early-account views are noise).
