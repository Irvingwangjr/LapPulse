# Change Proposal: Marketing Content Pipeline (Script → Generate → Review → Publish)

- **Date**: 2026-12-03
- **Status**: Approved in chat ("第一个直接定了"; public repo OK)
- **Scope of this change**: conventions + review tooling (PR 1). Simulator recording scenarios and generation automation are PR 2.

## Why
The first two TikTok cuts showed the same failure mode as early App Store copy:
1. **Claims drifted from the product.** The "missed laps" cut showed a `⚠ 2 laps missing` auto-detection badge, a `+2 Lengths` one-tap button, and pace/SWOLF improving after adding laps. None of these exist: `LapFixerSheet.addMissedLap()` adds **one** length per tap using the swim's **average** lap time and strokes, so pace/SWOLF stay roughly unchanged. Shipping that would earn "false advertising" reviews and violates TikTok/FTC rules on misleading content.
2. **Competitor/Apple bashing and trademarks** ("Zero third-party watch crashes", "APPLE WATCH MISCOUNT … Again", "Garmin") came back — the same copy we removed from ASO in #1.
3. **Format issues** (captions inside TikTok's UI safe zone, 60 s feature lists, AI person speaking in first person).
4. **Review is manual and lossy**: videos are sent one by one in chat, reviewed by eye, and nothing is versioned next to the code/UX they describe.

## What Changes
1. `MARKETING_PLAYBOOK.md` — durable rules (format, hook, safe zones, truthful product footage, AI disclosure, no disparagement/trademarks, CTA, storage, metrics loop).
2. `marketing/claims.yml` — whitelist of product claims, each tied to **code evidence** (`path::symbol`) and/or **automated tests**; lint fails if the evidence disappears.
3. `marketing/banned.yml` — regex list of banned phrasings with reasons (auto-detection, "1 tap" for multiple lengths, pace-improves-after-fix, third-party trademarks, disparagement, absolute accuracy).
4. `marketing/_template/script.md` — per-video script with YAML front matter (claims, captions with on-screen position, shots with source, AI flags, CTA).
5. `scripts/marketing_review.py` — `lint` (static, no video) and `review` (ffmpeg frame extraction: contact sheet, hook frames, scene keyframes, safe-zone overlay, `meta.json`, `report.md`).
6. `scripts/marketing_publish.sh` — local one-shot: push script branch → upload video to a **draft GitHub Release** → trigger CI review → download review bundle → commit `review/` → open PR.
7. `.github/workflows/marketing-review.yml` — `lint` on PRs touching marketing; `review` via `workflow_dispatch` (ubuntu, ffmpeg).
8. `AGENTS.md` §5 — marketing content must follow the playbook and pass the review gate.
9. First sample: `marketing/tiktok/2026-12-03-missed-laps/script.md`, rewritten to match real app behavior.

## Non-Goals (PR 1)
- No video generation automation (Seedance stays in the owner's local CLI).
- No simulator recording scenario yet (`-LapPulseMarketingScenario`), no auto-posting (Postiz), no LLM review step in CI.
- No video files in git (only scripts + extracted review images).

## Edge Cases
- Draft releases are visible only to collaborators with push access, so unposted cuts stay private in this public repo.
- PRs/commits made with `GITHUB_TOKEN` do not trigger other workflows; therefore the **local script commits `review/`** with the owner's identity so required checks run on the PR head.
- `review` must work without PyYAML-heavy deps: only `python3-yaml` + `ffmpeg`.
- AI-generated people: captions in first person are rejected by lint (FTC fake-testimonial risk); `tiktok_ai_label: true` is required.

## Tasks
See [tasks.md](tasks.md).
