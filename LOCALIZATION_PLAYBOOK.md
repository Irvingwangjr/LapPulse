# Global Localization & Transcreation Playbook (iOS Indie Studio)

> **Golden Rule**: Never launch a localized App Store page (`ja`, `de-DE`, `es-MX`, etc.) without native in-app localization + locale-aware UX. In high-ARPU markets like Japan, a Japanese Store Title + English App UI guarantees Day-1 1★ reviews (`「日本語非対応でした」`).

---

## 1. Apple Hard Character Limits (Enforced by `preflight_audit.py`)
| Field | Max Chars | Notes |
|---|---:|---|
| App Store **Name (Title)** | **30** | Put highest-volume local keyword first + cute local nickname / brand continuity (`2.3.7` safe!) |
| App Store **Subtitle** | **30** | Hit the #1 local emotional pain point + differentiator (no bank login / privacy) |
| App Store **Keywords** | **100** | Comma-separated, NO spaces after commas (`a,b,c`), don't repeat words already in Title/Subtitle |
| **Promotional Text** | **170** | Can be updated anytime without a new build |

---

## 2. Market-by-Market Transcreation Playbook

### 🇯🇵 Japan (`ja` — Highest ARPU / RPD & X/Twitter Indie Discovery)
- **Why Japan Wins**: ~65–70% iOS share, Top 1–2 global ARPU, ultra-low churn, deep culture of personal budgeting/utilities (`家計簿`, `固定費見直し`), high privacy sensitivity, and #1 global X/Twitter engagement (`#個人開発`, `#iPhone便利アプリ`).
- **Naming & Wordplay (諧音 / 語呂合わせ / 4-Mora Katakana)**:
  - Japanese users love cute 4-mora katakana brand nicknames & rhythmic onomatopoeia (`スッキリ` = tidy/refreshed, `ぴたっと` = stop precisely, `まるっと` = all-in-one, `見える化` = visualization).
  - **Best Title Formula (ASO + Brand Safe)**: `<#1 Local Keyword>・<4-Mora Nickname> (<EnglishBrand>)` (e.g., `サブスク管理・サブパル (SubPulse)` — `サブパル` echoes `SubPulse` AND plays on `Sub + Pal`!).
- **UI Copy & Tone**:
  - Use crisp short tab labels (`ホーム`, `サブスク`, `更新予定`, `設定`) — never stiff literal translations like `概要` or `サブスクリプション一覧` that wrap inside floating tab pills.
  - Use polite `です・ます` for descriptions/alerts, warm encouraging microcopy (`今週はスッキリ！`, `ムダなく把握`), and Apple Japan's official auto-renewable subscription disclosure wording on the Paywall.
  - Anchor analogies to local prices (`カフェラテ約 X 杯分/月` ≈ ¥500–750 matches $5 USD).
- **Japan Technical Traps (MUST CHECK EVERY APP!)**:
  1. **Default Currency**: Auto-select `JPY (¥)` when `Locale.current` is JP/ja.
  2. **Zero Decimals**: Never show `¥1,590.00` or pre-fill `1590.00` in text inputs — always `%.0f` for `JPY`.
  3. **OCR / Text Parsing**: Include `"ja-JP"` in `VNRecognizeTextRequest.recognitionLanguages`; parse thousands commas (`1,590` → `1590`, NOT `1.59`!) and suffix `円` (`1,590円`); never misclassify `¥980/月` as `CNY` just because of kanji `月`/`年` (check for Kana / `円` first!).
  4. **Local Presets**: Include authentic Japanese services/prices (`Amazonプライム ¥600`, `Netflix ¥1,590`, `YouTube Premium ¥1,280`, `U-NEXT ¥2,189`, `ABEMA`, `dアニメストア`, `Nintendo Switch Online`).
  5. **Screenshots**: Localize App Store screenshots into Japanese for `ja` store listing!

### 🇩🇪 Germany / DACH (`de-DE` — Europe's Privacy & Anti-Trap Powerhouse)
- **Cultural Triggers**: Obsessive about privacy (`Datenschutz`, `100 % Lokal`), hates bank login sharing (`Ohne Banklogin`), and searches specifically for **`Abo-Falle`** (subscription trap), **`Fixkosten im Griff`**, and **`Kündigungs-Wecker`** (cancellation alarm).
- **Tone**: Friendly modern `Du` (standard across top German apps like N26 / Finanzguru), never overly stiff corporate `Sie`.
- **Technical Traps**: Parse European decimal commas (`12,99 €` → `12.99`), default currency `EUR`, watch longer German words in tight buttons/tabs (`Abos` instead of `Abonnements`).

### 🇪🇸 Spanish / LATAM & Spain (`es-MX` — High Organic Growth)
- **Cultural Triggers**: Famous regional personal-finance concepts **`gastos hormiga`** ("ant expenses" — tiny recurring leaks) and **`cobros fantasma`** ("ghost charges"), plus `sin claves bancarias` (no bank passwords).
- **Technical Traps**: Keep tab labels short (`Resumen`, `Suscrip.`, `Próximos`, `Ajustes`) so they never truncate on compact iPhones.

### 🇺🇸 English (`en-US` / `GB` / `CA` / `AU` — Global Anchor)
- **Cultural Triggers**: Lead with sharp differentiation vs bloated VC competitors (`No Bank Login`, `100% On-Device`, `5-Second Setup`).
- **Format Safety**: Always keep `en.lproj` as the canonical schema for key parity and C-format specifier audits.

### 🇨🇳 Simplified Chinese (`zh-Hans` — Overseas Diaspora / AI Power Users)
- **Cultural Triggers**: High-resonance native terms like **`自动续费刺客`**, **`纯本地零上传`**, **`多币种海外订阅`** (targets overseas students, nomads, and AI tool subscribers even when `CHN` storefront is excluded).

---

## 3. Crash-Proof `String(format:)` Rules
1. **NEVER pass `Int` or `Double` to `%@`** — causes instant `EXC_BAD_ACCESS` on physical iPhones (even if Simulator skips it when StoreKit products fail to load!).
2. **Always use explicit positional specifiers** (`%1$@`, `%2$d`) whenever a string has 2+ arguments, because Japanese/Chinese/German word order frequently swaps argument positions relative to English!
3. Run `python3 scripts/preflight_audit.py --project <app>` on every PR and before every TestFlight build.
