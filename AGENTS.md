# AI Agent Rules for Indie Studio iOS Factory

## 1. Strict Workspace & Corporate Isolation
- All personal indie apps live strictly under `/Users/bytedance/workspace/agent-workspace/<AppName>`.
- NEVER scaffold, commit, or store personal indie code/credentials inside any corporate repository or Feishu.

## 2. Mandatory Day-0 Global Localization & Transcreation Standard
Every new iOS app created from this template MUST ship with **cultural transcreation (创译)** — NEVER English-only UI under localized App Store metadata:
1. **Store ↔ Binary Language Parity**: Every locale enabled in `fastlane/metadata.json` (`en-US`, `zh-Hans`, `ja`, `de-DE`, `es-MX`) MUST have a complete, `plutil`-verified `<lang>.lproj/Localizable.strings` bundled in `project.yml`.
2. **Cultural Idioms > Literal Translation**: Follow [LOCALIZATION_PLAYBOOK.md](LOCALIZATION_PLAYBOOK.md) — use native nicknames/onomatopoeia in Japanese (`スッキリ`, `見える化`, `銀行連携は不要`), anti-trap privacy framing in German (`Abo-Falle`, `Ohne Banklogin`), and local financial idioms in Spanish (`gastos hormiga`, `cobros fantasma`).
3. **Locale-Aware Runtime Defaults**:
   - Auto-detect default currency from `Locale.current.currency` (`JPY` in Japan, `EUR` in DE/ES, `USD` in US).
   - Zero-decimal currencies (`JPY`, `KRW`) MUST format without `.00` in display AND text fields.
   - Any quick presets, sample data, or OCR/regex parsers MUST handle Japanese thousands commas (`1,590`), suffix units (`1,590円`), European decimal commas (`10,99 €`), and `"ja-JP"` Vision recognition.
4. **Hard Preflight Gate Before Any Build/Submission**:
   - Always run `python3 scripts/preflight_audit.py --project <app_dir>` and fix 100% of failures before pushing a release tag or submitting to App Store Connect.
   - Never pass `Int` to `%@` in `String(format:)` — always run the format-specifier type audit.

## 3. Spec-Driven Development
- Draft a concise Proposal (`specs/changes/` or chat proposal) covering Why / What Changes / Non-Goals / Edge Cases / Tasks before building non-trivial features.
- Keep `HUMAN_5MIN_CHECKLIST.md` updated whenever Apple changes API coverage.

## 4. Apple Account Protection — Guideline 4.3(a)/(b) & 6-Week Sunset Discipline
We operate on a **single $99/year personal Apple Developer account** — protecting account health takes absolute priority over shipping speed:
1. **Guideline 4.3(a) Zero-Reskin Rule**: NEVER ship multiple apps with identical layout, navigation skeleton, or swapped-theme UI. Every new app MUST have a domain-native interaction model (e.g., timer/split-pacing cockpit vs. practice studio vs. subscription ledger) and distinct visual hierarchy.
2. **Guideline 4.3(b) Zero-Portfolio-Spam Rule**: Do not flood the same saturated niche with overlapping utility clones. Validate blue-ocean demand first via `ug-engine score-niches` (official Apple iTunes Search API — US + JP) before scaffolding.
3. **3-Tier Monetization + Review Flywheel Default**: Every new app ships with **Yearly (7-day free trial) + Lifetime Non-Consumable buy-out + Monthly** in StoreKit 2, plus `ReviewPrompter` triggered ONLY at genuine high-value moments (never on cold launch or paywall dismiss).
4. **Day-3 ASO Signal & 6-Week Sunset Discipline**:
   - Register target US/JP/DE keywords in `ug-engine` (`aso-rank`) on launch day; inspect Day-3 organic rank movement.
   - If an app shows **zero organic rank traction & zero revenue after 6 weeks** (after 1 metadata/screenshot iteration), **remove from sale cleanly** instead of accumulating unmaintained zombie apps on the account.

## 5. Marketing Content Truthfulness Gate
- All promotional videos/scripts live in `marketing/<platform>/<YYYY-MM-DD-slug>/` and follow [MARKETING_PLAYBOOK.md](MARKETING_PLAYBOOK.md).
- Every product statement MUST reference a claim in `marketing/claims.yml` that points at real code/tests; app UI footage MUST be a real simulator/device recording, never mocked or AI-generated.
- Run `python3 scripts/marketing_review.py lint` before opening a PR and publish cuts only via `scripts/marketing_publish.sh` (video → draft GitHub Release, review bundle → PR). Never commit video files.
- AI-generated people: enable the platform's AI-content label and never caption them in first person.
