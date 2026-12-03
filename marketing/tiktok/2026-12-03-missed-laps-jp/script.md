---
platform: tiktok
locale: ja-JP
title: "2,000m泳いだのに、ウォッチは1,950m。"
target_seconds: 15
release_tag: mkt-2026-12-03-missed-laps-jp
ai_person: false
tiktok_ai_label: false
claims:
  - lap_fixer_add_missed_length
  - lap_fixer_totals_update
  - lap_fixer_non_destructive
  - apple_watch_workout_app
cta: "App Storeで「LapPulse」を検索"
captions:
  - {t: [0.0, 2.2], y: 0.24, text: "ウォッチは 1,950 m。"}
  - {t: [0.4, 2.2], y: 0.32, text: "でも本当は 2,000 m 泳いだ。"}
  - {t: [2.2, 3.4], y: 0.28, text: "ターンでのカウント漏れ、あるある。"}
  - {t: [3.4, 6.0], y: 0.16, text: "LapPulseで抜けラップを修正"}
  - {t: [6.0, 10.6], y: 0.16, text: "1タップで+1本ずつ追加 → 保存"}
  - {t: [10.6, 11.6], y: 0.16, text: "2,000 mに反映 · 週間累計＆PRも更新"}
  - {t: [11.6, 12.6], y: 0.16, text: "ヘルスケアの元データはそのまま"}
  - {t: [12.6, 15.0], y: 0.60, text: "App Storeで「LapPulse」を検索"}
shots:
  - {id: hook,   t: [0, 2.2],    source: template, note: "インパクトのある数字対比（1,950 m vs 2,000 m）を1秒以内で提示"}
  - {id: bridge, t: [2.2, 3.4],  source: template, note: "ターンや伸びの大きい泳ぎでのカウント漏れへの共感"}
  - {id: fix,    t: [3.4, 10.8], source: simulator, scenario: lapfix_1950, shows_ui: true, note: "日本語UI実録：水泳ログ → 1,950 m → ラップ修正 →「抜けラップを追加 (+1本)」を2回タップ → 保存"}
  - {id: result, t: [10.8, 12.6], source: simulator, scenario: lapfix_1950, shows_ui: true, note: "詳細画面が2,000 mに即反映 → プール概要の週間累計も更新"}
  - {id: cta,    t: [12.6, 15],  source: template}
---

## Idea
プールで泳いだあと、ターンや長いグライドで Apple Watch のラップ計測が 1〜2 本抜けることはよくある。Apple ヘルスケア標準ではラップの手動補完ができないが、LapPulse なら元データを一切壊さずに数秒で抜けラップを手動追加できる。

## Beat sheet
| t | Picture | On-screen text | Audio |
|---|---|---|---|
| 0–2.2 s | アクア背景に数字対比フック（1,950 m vs 2,000 m） | 「ウォッチは 1,950 m。」 / 「でも本当は 2,000 m 泳いだ。」 | 軽快なビートまたはプール環境音 |
| 2.2–3.4 s | 共感ブリッジ | 「ターンでのカウント漏れ、あるある。」 | |
| 3.4–10.8 s | 実機シミュレータ日本語 UI 収録：水泳ログ → 1,950 m → ラップ修正 →「抜けラップを追加 (+1本)」を2回タップ → 保存 | 「LapPulseで抜けラップを修正」 → 「1タップで+1本ずつ追加 → 保存」 | 軽いタップ音×2 |
| 10.8–12.6 s | 詳細画面が 2,000 m にリアルタイム更新 → プール概要の週間累計も更新 | 「2,000 mに反映 · 週間累計＆PRも更新」 → 「ヘルスケアの元データはそのまま」 | |
| 12.6–15 s | エンドカード：アプリアイコン＋ロゴ＋CTA | 「App Storeで「LapPulse」を検索」 | |

## Product truth check
- `lap_fixer_add_missed_length`: 自動検出ではなく手動追加。「抜けラップを追加 (+1本)」を1本につき1タップ（2本分＝2回タップ）してから保存する実画面を使用。追加ラップは平均タイム・平均ストロークを複製するため、ペースやSWOLFが速くなったとは一切表現しない。
- `lap_fixer_totals_update`: 距離（1,950 m → 2,000 m）、週間累計、自己ベスト（PR）への反映のみを訴求。
- `lap_fixer_non_destructive`: 「ヘルスケアの元データはそのまま」— LapPulse は Apple ヘルスケアへ書き戻さず、いつでも元データにリセット可能。
- `apple_watch_workout_app`: Apple Watch 標準の「ワークアウト」アプリで記録し、Apple ヘルスケア経由で読み込む前提。
- 全アプリ画面は `lapfix_1950` シナリオ（25m プール・78ラップ・1,950 m）の `ja-JP` 実録映像。`(Sample)` やデモ表示なし。

## Posting
- Caption: "2,000m泳いだのに1,950m…ターンでのカウント漏れ、LapPulseならヘルスケアの元データはそのままで1タップ+1本ずつ補完できます🏊‍♂️ #水泳 #スイミング #AppleWatch #競泳 #プール"
- Pinned comment: "App Storeで「LapPulse」と検索！Apple Watchのワークアウト記録をそのまま読み込めます。"
- Account: 日本市場向け TikTok アカウント（`ja-JP` 単独運用）。
