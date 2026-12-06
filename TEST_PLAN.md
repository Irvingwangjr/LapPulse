# LapPulse — Living Test Plan & 100% Coverage Tree (`TEST_PLAN.md`)

> **Studio 100% Coverage Gate (Enforced by `preflight_audit.py` + `ios-ci-qa.yml`)**:
> 1. **Before implementing any new feature, screen, or bugfix**, add its leaf nodes to this tree first.
> 2. **Before committing or shipping to TestFlight**, every leaf node MUST be backed by automated tests (`LapPulseTests`, `LapPulseUITests`, `sim_visual_qa.sh`, or `preflight_audit.py`) and marked `✅` (zero open gaps or unchecked items).

## Feature × State Coverage Tree (40 / 40 = 100% Automated ✅)

```text
LapPulse Test Coverage Tree (100% Automated)
├── 1. 首次启动 & 引导流 (Onboarding)
│   ├── 1.1 打字机开屏 -> 5步档案配置 -> 进入示例主页 ................ ✅ XCUITest + 📸
│   ├── 1.2 开屏点「跳过」直达主页 .................................. ✅ XCUITest
│   ├── 1.3 刻度尺边界 (2,000m / 40,000m) + 泳力目标与 50m SWOLF 换算 ✅ XCTest (Unit)
│   └── 1.4 HealthKit 无数据降级 + 示例共存切换 + 覆盖合并与重置 ...... ✅ XCTest (Unit)
│
├── 2. 泳池总览 (Pool Hub)
│   ├── 2.1 空状态（关闭演示且 0 条记录 -> 引导卡 -> 一键进示例） ..... ✅ XCUITest + 📸
│   ├── 2.2 示例模式横幅 -> 手动记 1 场真实泳训后自动关闭演示 ......... ✅ XCUITest (回归断言)
│   ├── 2.3 17周打卡热力墙：52周全年弹层 & 4:5 分享墙打开与关闭 ...... ✅ XCUITest + 📸
│   ├── 2.4 周一 ISO 周统计与打卡墙 100% 一致 ....................... ✅ XCTest (Unit)
│   ├── 2.5 最近一场速报 -> 堆叠详情弹窗 -> 下滑手势关闭 ............. ✅ XCUITest + 📸
│   ├── 2.6 SWOLF 3 秒解释指南弹窗打开与关闭 ........................ ✅ XCUITest + 📸
│   ├── 2.7 同天多场单次分柱趋势(防堆叠) + 下拉刷新与前台无感自动同步 .. ✅ XCTest + 📸
│   ├── 2.8 泳池总览 月/季/年 历史周期翻页、柱状图联动与列表按月分组 ..... ✅ XCTest (Unit)
│   └── 2.9 问卷目标驱动的首页/详情自适应排布、无表手动入口与设置即时切换 .. ✅ XCTest (Unit)
│
├── 3. 游泳记录列表 (Swims Log)
│   ├── 3.1 泳姿筛选（蝶泳空状态卡片 & 切回全部恢复列表） ............ ✅ XCUITest + 📸
│   ├── 3.2 开放全历史基础遥测（含热量）+ 第 6 场深度分析锁弹 Paywall .. ✅ XCUITest
│   ├── 3.3 点击记录 -> 堆叠详情弹窗(遮蔽 TabBar) -> ✕ 关闭返回 ...... ✅ XCUITest + 📸
│   ├── 3.4 手动记录详情删除 & 长按菜单删除（不与横滑切 Tab 冲突） .. ✅ XCUITest
│   ├── 3.5 等距多泳姿确定性主泳姿 + 跨泳姿防误报衰减 + 短日期防截断 .. ✅ XCTest (Unit)
│   └── 3.6 热量 activeEnergyKcal 全链路展示（详/列/总览/CSV）与空值保护 ✅ XCTest + XCUITest
│
├── 4. 手动记一场 & 错趟修正 (Manual Log & Lap Fixer)
│   ├── 4.1 多泳姿混游(200自+200蛙 / 4×100 IM)分段加权算法 ........... ✅ XCTest (Unit)
│   ├── 4.2 一键 4×100 IM 模板 -> 保存落库 -> 列表可见 ............... ✅ XCUITest + 📸
│   ├── 4.3 详情页 -> 错趟修正 -> 补加 +1 趟保存 -> 详情当场实时刷新 .. ✅ XCUITest + 📸
│   └── 4.4 修正后点击「还原 Apple 健康原始数据」-> 实时还原 1,500m .. ✅ XCUITest
│
├── 5. PR 荣誉墙 / 趋势 / CSS (Records & CSS)
│   ├── 5.1 纯游配速剔除休息 / SWOLF / DPS / PR 归属计算 ............. ✅ XCTest (Unit)
│   ├── 5.2 CSS 400/200 阈值与区间排序 + 非法输入防崩 ................ ✅ XCTest (Unit)
│   ├── 5.3 非 Pro 点击趋势曲线解锁 CTA -> 弹出 Paywall ............. ✅ XCUITest + 📸
│   ├── 5.4 HealthKit 仅用 .lap 事件建趟（.segment 兜底）不重复计距 . ✅ XCTest (Unit)
│   ├── 5.5 单趟 PR 按最常用池长统计 + 最佳平均配速 + 公开水域 ...... ✅ XCTest (Unit)
│   ├── 5.6 PR 最佳 SWOLF 绑定真实池长（25m/50m 标尺与段位精准匹配） .. ✅ XCTest (Unit)
│   ├── 5.7 教练深度诊断（划频/划幅归因、掉速拐点、有氧心率、下次主项） ✅ XCTest (Unit)
│   └── 5.8 Lap Fixer 修正后趋势、PR、CSV 与 .FIT 全链路数据一致性 ... ✅ XCTest (Unit)
│
├── 6. 设置 / 付费墙 / 分享海报 / CSV / FIT (Settings, IAP, Share & Export)
│   ├── 6.1 公制 <-> 英制实时切换无截断 ............................. ✅ XCUITest + 📸
│   ├── 6.2 周/月目标步进器 (+ / -) 实时增减与恢复 ................... ✅ XCUITest
│   ├── 6.3 4:5 战报海报渲染打开关闭 + CSV(含热量) 导出完整性 ........ ✅ XCUITest + XCTest + 📸
│   ├── 6.4 付费墙吸底首屏免滚动 CTA、恢复购买无闪退与防重叠关闭 ...... ✅ XCUITest + 📸
│   ├── 6.5 已有真实记录时设置内演示模式开关即时生效 + 同步状态引导 .... ✅ XCUITest + 📸
│   └── 6.6 Garmin FIT 2.0 二进制导出（Header/CRC-16/修正后泳趟） ... ✅ XCTest (Unit)
│
├── 7. 多语言 & 发版红线 (5-Locale & Compliance)
│   ├── 7.1 5 国 Localizable.strings 语法 / Key 对齐 / %@ 防崩 ...... ✅ preflight_audit CI
│   ├── 7.2 禁用词巡检（零闪退/零账号/竞品商标）& HealthKit/TEST_PLAN ✅ preflight_audit CI
│   └── 7.3 中文(zh-Hans) + 德文(de) + 英文(en) 多语言长文案防爆版截屏 ✅ sim_visual_qa CI
│
└── 8. 可观测性、崩溃日志与匿名停留时长 (Sentry + PostHog)
    ├── 8.1 Sentry 崩溃/卡顿/MetricKit/结构化日志 + PII 脱敏与空 DSN 保护 ✅ XCTest (Unit)
    ├── 8.2 PostHog 匿名埋点 + HealthKit 5.1.3 敏感字段防火墙 + QA 静默 . ✅ XCTest (Unit)
    ├── 8.3 页面停留时长单调计时 + 300ms 防抖 + 退后台结算排除锁屏时长 .. ✅ XCTest (Unit)
    └── 8.4 内测共创反馈校验、30s 冷却防刷与零健康/零文本外泄防火墙 ..... ✅ XCTest (Unit)
```

## Traceability Checklist (40 / 40 Automated)

- [x] `1.1` 6-step swimmer onboarding -> Pool Hub (`LapPulseFlowUITests.testOnboardingCompleteFlowReachesPoolHub`, `qa_splash/onb_1/onb_4/onb_5.png`)
- [x] `1.2` Mid-onboarding Skip -> Pool Hub (`LapPulseFlowUITests.testOnboardingSkipDirectToHubFlow`)
- [x] `1.3` Skill pace/SWOLF 25m↔50m scaling & ruler weekly goal bounds (`SwimAnalyticsEngineTests.testSwimmerProfileTargetsAndRulerGoalBounds`)
- [x] `1.4` Empty/Demo coexistence toggle, LapFixer override merge & reset (`SwimAnalyticsEngineTests.testSwimRepositoryDemoFallbackOverridesAndReset`)
- [x] `2.1` Pool Hub Empty State -> Try Demo restore (`LapPulseFlowUITests.testEmptyStateAndDemoRestoreFlow`, `qa_empty.png`)
- [x] `2.2` Demo mode turns off cleanly after saving 1st manual swim (`LapPulseFlowUITests.testManualMultiStrokeCreationDemoHideAndSwipeDeleteFlow`)
- [x] `2.3` HabitKit 52-week sheet & 4:5 annual share wall open/close (`LapPulseFlowUITests.testHabitGridFullYearAndShareWallFlow`)
- [x] `2.4` Monday ISO week parity between PR records & HabitKit grid (`SwimAnalyticsEngineTests.testMondayISOWeekParityBetweenRecordsAndHabitGrid`)
- [x] `2.5` Latest Swim stacked sheet open & natural swipe-down dismissal (`LapPulseFlowUITests.testHubLatestSwimShareCardAndSwipeDownDismissal`, `qa_detail.png`)
- [x] `2.6` SWOLF 3-second visual explainer open & dismiss (`LapPulseFlowUITests.testHubLatestSwimShareCardAndSwipeDownDismissal`, `qa_swolf.png`)
- [x] `2.7` Per-session non-stacking trend bars, pull-to-refresh & HealthKit foreground auto-sync (`PoolHubView`, `HealthKitSwimService`, `qa_hub.png`)
- [x] `2.8` Historical period navigation (Month / Quarter / Year) with synced distance/ring/chart buckets, future clamping, latest-swim quick jump & monthly log grouping (`SwimAnalyticsEngineTests.testSwimPeriodEngineMonthQuarterYearAggregationAndMonthlyGrouping`)
- [x] `2.9` Goal-driven adaptive Pool Hub section ordering, hero/debrief KPI focus, detail chip & chart defaults, manual-device onboarding/empty CTA, and live Settings goal switcher (`SwimAnalyticsEngineTests.testGoalDrivenDashboardLayoutCustomizationMatrix`)
- [x] `3.1` Stroke filter empty state (Butterfly) & restore All (`LapPulseFlowUITests.testStrokeFilterPaywallLockAndTrendsPaywallFlow`)
- [x] `3.2` Open history for all swims: 6th swim opens `SwimDetailView` with free hero telemetry + calories, and tapping `proDeepAnalysisUnlockButton` presents Paywall (`LapPulseFlowUITests.testStrokeFilterPaywallLockAndTrendsPaywallFlow`)
- [x] `3.3` Swim log stacked sheet covers TabBar & `✕` button cleanly returns (`LapPulseFlowUITests.testSwimLogStackedSheetLapFixerLiveRefreshAndResetFlow`)
- [x] `3.4` Manual swim conflict-free delete from stacked detail sheet & context menu (`LapPulseFlowUITests.testManualMultiStrokeCreationDemoHideAndSwipeDeleteFlow`)
- [x] `3.5` Deterministic equal-distance multi-stroke tie-break, cross-stroke fade guard & compact date formatting (`SwimAnalyticsEngineTests.testEqualDistanceMultiStrokeTieBreakAndNoFalseFadeInsight`)
- [x] `3.6` Active calories (`activeEnergyKcal`) shown in Detail/Log/Hub/CSV and cleanly omitted when nil or zero (`SwimAnalyticsEngineTests.testCSVExporterProducesValidHeaderAndRows`, `LapPulseFlowUITests.testStrokeFilterPaywallLockAndTrendsPaywallFlow`)
- [x] `4.1` Multi-stroke segment proportional timing & RPE/gear round-trip (`SwimAnalyticsEngineTests.testMultiStrokeManualSegmentsDistribution`, `testUnitFormattingAndGearCSVRoundTrip`)
- [x] `4.2` Manual 4×100 IM template creation & persistence (`LapPulseFlowUITests.testManualMultiStrokeCreationDemoHideAndSwipeDeleteFlow`, `qa_manual.png`)
- [x] `4.3` LapFixer +1 missed lap save triggers live 1,500m -> 1,525m refresh on Detail sheet (`LapPulseFlowUITests.testSwimLogStackedSheetLapFixerLiveRefreshAndResetFlow`, `qa_lapfixer.png`)
- [x] `4.4` LapFixer Reset restores original 1,500m live on Detail sheet (`LapPulseFlowUITests.testSwimLogStackedSheetLapFixerLiveRefreshAndResetFlow`)
- [x] `5.1` Active pace excluding rest, SWOLF/DPS, PR attribution & formatter edge safety (`SwimAnalyticsEngineTests.testActivePaceExcludesRestTime`, `testSwolfAndDPSCalculation`, `testSampleSwimDataAndFormatterSafety`)
- [x] `5.2` CSS 400/200 threshold pace zone ordering & invalid input guards (`SwimAnalyticsEngineTests.testCSSCalculationAndEdgeGuards`)
- [x] `5.3` Non-Pro SWOLF trend lock button opens Paywall (`LapPulseFlowUITests.testStrokeFilterPaywallLockAndTrendsPaywallFlow`, `qa_records.png`)
- [x] `5.4` HealthKit lap reconstruction uses `.lap` only, `.segment` fallback, no double-counted distance (`SwimLapParserAndRecordsTests.testLapsAndSegmentsMixedDoesNotDoubleCountDistance`, `testLapsOnly`, `testSegmentsOnlyFallback`, `testNoLapOrSegmentEventsReturnsEmptyForCallerFallback`)
- [x] `5.5` Lap PRs scoped to most common pool length (tie-break, yards bucket, open-water-only) & best average pace (`SwimLapParserAndRecordsTests.testLapRecordsUseMostCommonPoolLength`, `testDominantPoolTieBreaksToMostRecentAndKeepsYardsSeparate`, `testOpenWaterOnlyHasNoLapRecordsButKeepsAveragePace`, `testSwolfImprovedInsightIgnoresOtherPoolLengths`)
- [x] `5.6` PR best SWOLF tracks true session pool length for accurate 25m/50m grading (`SwimAnalyticsEngineTests.testBestSwolfTracksTruePoolLengthForAccurateGrading`)
- [x] `5.7` Deep Coach Diagnostics: stroke-breakdown vs. cadence-fade attribution, fatigue inflection lap, interval consistency, cross-session aerobic HR efficiency, and CSS next-swim focus (`SwimAnalyticsEngineTests.testCoachDiagnosticsAttributionInflectionAerobicAndNextSet`)
- [x] `5.8` Post-Lap-Fixer override consistency across Trends, PRs, CSV, and `.FIT` export (`SwimAnalyticsEngineTests.testPostLapFixerConsistencyAcrossRecordsCSVAndFIT`)
- [x] `6.1` Settings Metric <-> Imperial live switch (`LapPulseFlowUITests.testSettingsUnitSwitchAndGoalSteppersFlow`, `qa_settings.png`)
- [x] `6.2` Weekly & Monthly goal `+ / -` steppers mutate and revert cleanly (`LapPulseFlowUITests.testSettingsUnitSwitchAndGoalSteppersFlow`)
- [x] `6.3` 4:5 OLED Share Card open/close & CSV export header/row integrity including Calories (`LapPulseFlowUITests.testHubLatestSwimShareCardAndSwipeDownDismissal`, `SwimAnalyticsEngineTests.testCSVExporterProducesValidHeaderAndRows`, `qa_sharecard.png`)
- [x] `6.4` Paywall sticky above-the-fold CTA & Restore Purchases hittable without scroll + non-overlapping cancel (`LapPulseFlowUITests.testStrokeFilterPaywallLockAndTrendsPaywallFlow`, `qa_paywall.png`)
- [x] `6.5` Settings Demo Mode toggle works alongside manual swims + Apple Health sync status & guide (`LapPulseFlowUITests.testManualMultiStrokeCreationDemoHideAndSwipeDeleteFlow`, `qa_settings.png`)
- [x] `6.6` Pure-Swift Garmin FIT 2.0 binary export header magic, CRC-16, FIT epoch timestamps, and post-Lap-Fixer lengths/pool length (`SwimAnalyticsEngineTests.testFITExporterProducesValidBinaryWithCRC16AndFixedLaps`)
- [x] `7.1` 5-locale `.strings` syntax, key parity & `%@` format crash safety (`preflight_audit.py`, `ios-ci-qa.yml`)
- [x] `7.2` Banned copy check, trademark keyword guard, AppIcon wiring, HealthKit keys & `TEST_PLAN.md` 0-gap gate (`preflight_audit.py`, `ios-ci-qa.yml`)
- [x] `7.3` Multi-locale (`zh-Hans`, `de`, `en`) layout overflow screenshot verification (`scripts/sim_visual_qa.sh`, `ios-ci-qa.yml`)
- [x] `8.1` Sentry observability config sanitization, PII/UUID/token scrubber & HealthKit attribute filter (`SwimAnalyticsEngineTests.testObservabilityScrubberAndConfigSanitization`)
- [x] `8.2` PostHog personless payload, `app=lappulse` isolation, HealthKit 5.1.3 forbidden-key firewall & QA suppression (`SwimAnalyticsEngineTests.testTelemetryPayloadPrivacyHealthKitFirewallAndQASuppression`)
- [x] `8.3` Monotonic screen dwell timing, `<0.3s` bounce filter, background flush excluding lock-screen time & upper clamp (`SwimAnalyticsEngineTests.testScreenDwellTrackerTimingDebounceAndBackgroundFlush`)
- [x] `8.4` Beta co-creation feedback validation (3–500 chars, nickname cap, anonymous default), 30s cooldown guard & PostHog privacy firewall (`SwimAnalyticsEngineTests.testBetaFeedbackValidationCooldownAndPrivacyFirewall`)
