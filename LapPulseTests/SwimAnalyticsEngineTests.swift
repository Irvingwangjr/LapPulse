import Foundation
import SwiftData
import XCTest
@testable import LapPulse

final class SwimAnalyticsEngineTests: XCTestCase {

    func testActivePaceExcludesRestTime() {
        let now = Date()
        let activeLaps = (1...40).map { i in
            SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: 25.0,
                strokeCount: 12,
                strokeStyle: .freestyle,
                averageHeartRate: 150,
                isRest: false
            )
        }
        let restLap = SwimLap(
            index: 41,
            distanceMeters: 0,
            durationSeconds: 300.0,
            strokeCount: nil,
            strokeStyle: .freestyle,
            averageHeartRate: 115,
            isRest: true
        )
        let session = SwimSession(
            id: "test-active-pace",
            startDate: now,
            endDate: now.addingTimeInterval(1300),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .manual,
            sourceName: "Manual",
            activeEnergyKcal: 300,
            averageHeartRate: 148,
            maxHeartRate: 166,
            heartRateZoneMinutes: [:],
            laps: activeLaps + [restLap],
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 1000,
            rawDurationSeconds: 1300
        )

        let metrics = SwimAnalyticsEngine.analyze(session: session)
        XCTAssertEqual(metrics.totalDistanceMeters, 1000, accuracy: 0.01)
        XCTAssertEqual(metrics.activeDurationSeconds, 1000, accuracy: 0.01)
        XCTAssertEqual(metrics.restDurationSeconds, 300, accuracy: 0.01)

        // 1000m in 1000s active = 100.0 s / 100m (1'40"), NOT 130s / 100m!
        let pace = metrics.activePacePer100(unit: .metric)
        XCTAssertNotNil(pace)
        XCTAssertEqual(pace ?? 0, 100.0, accuracy: 0.01)
        XCTAssertEqual(SwimFormatters.formatPace(pace), "1'40\"")
    }

    func testSwolfAndDPSCalculation() {
        let lap = SwimLap(
            index: 1,
            distanceMeters: 25,
            durationSeconds: 25.4,
            strokeCount: 12,
            strokeStyle: .freestyle,
            averageHeartRate: nil,
            isRest: false
        )
        XCTAssertEqual(lap.swolf, 37)
        XCTAssertEqual(lap.dpsMeters ?? 0, 25.0 / 12.0, accuracy: 0.001)

        let eval25 = SwolfSummary.evaluate(swolf: 37, poolLengthMeters: 25)
        XCTAssertEqual(eval25.rawValue, 37)
        XCTAssertGreaterThan(eval25.gaugeFraction, 0.2)
        XCTAssertLessThan(eval25.gaugeFraction, 0.5)

        // 50m Olympic pool SWOLF 72 normalizes near ~37.4 on 25m baseline
        let eval50 = SwolfSummary.evaluate(swolf: 72, poolLengthMeters: 50)
        XCTAssertEqual(eval50.normalized25m, 72.0 * 0.52, accuracy: 0.01)
    }

    func testMultiStrokeManualSegmentsDistribution() {
        let record = ManualSwimRecord(
            recordID: "manual-mix-test",
            startDate: Date(),
            distanceMeters: 400,
            activeDurationSeconds: 600,
            restDurationSeconds: 120,
            poolLengthMeters: 25,
            strokeStyle: .freestyle,
            averageStrokesPerLap: 13,
            averageHeartRate: 145,
            isOpenWater: false,
            notes: "200 Free + 200 Breast",
            segments: [
                ManualSwimSegment(strokeStyle: .freestyle, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil),
                ManualSwimSegment(strokeStyle: .breaststroke, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil)
            ],
            effortRPE: 3,
            gearTags: [.paddles, .pullBuoy]
        )

        let session = record.toSwimSession()
        let metrics = SwimAnalyticsEngine.analyze(session: session)

        XCTAssertEqual(metrics.totalDistanceMeters, 400, accuracy: 0.01)
        XCTAssertEqual(metrics.activeLaps.count, 16)
        XCTAssertEqual(metrics.restDurationSeconds, 120, accuracy: 0.01)
        XCTAssertEqual(metrics.strokeBreakdown.count, 2)
        XCTAssertEqual(session.effortRPE, 3)
        XCTAssertEqual(session.gearTags, [.paddles, .pullBuoy])

        let freeLaps = metrics.activeLaps.filter { $0.strokeStyle == .freestyle }
        let breastLaps = metrics.activeLaps.filter { $0.strokeStyle == .breaststroke }
        XCTAssertEqual(freeLaps.count, 8)
        XCTAssertEqual(breastLaps.count, 8)
        XCTAssertGreaterThan(breastLaps[0].durationSeconds, freeLaps[0].durationSeconds)
    }

    func testMondayISOWeekParityBetweenRecordsAndHabitGrid() throws {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday (aligned with SwimAnalyticsEngine & SwimHabitGridBuilder)

        // Sunday, Nov 29, 2026 12:00 local -> ISO week starts Monday Nov 23, 2026
        let sunday = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 12)))
        let mondaySameWeek = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 23, hour: 8)))
        let fridaySameWeek = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 8)))
        let prevSunday = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: 12)))

        func makeQuickSession(id: String, date: Date, meters: Double) -> SwimSession {
            SwimSession(
                id: id,
                startDate: date,
                endDate: date.addingTimeInterval(1200),
                isOpenWater: false,
                poolLengthMeters: 25,
                source: .manual,
                sourceName: "Manual",
                activeEnergyKcal: 250,
                averageHeartRate: 140,
                maxHeartRate: 158,
                heartRateZoneMinutes: [:],
                laps: [SwimLap(index: 1, distanceMeters: meters, durationSeconds: 1200, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: nil)],
                notes: "",
                hasUserEdits: false,
                rawDistanceMeters: meters,
                rawDurationSeconds: 1200
            )
        }

        let sessions = [
            makeQuickSession(id: "fri", date: fridaySameWeek, meters: 1500),
            makeQuickSession(id: "mon", date: mondaySameWeek, meters: 1000),
            makeQuickSession(id: "prev-sun", date: prevSunday, meters: 2000)
        ]

        let records = SwimAnalyticsEngine.computeRecords(sessions: sessions, unit: .metric, now: sunday)
        let metricsMap = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, SwimAnalyticsEngine.analyze(session: $0)) })
        let grid = SwimHabitGridBuilder.buildGrid(
            sessions: sessions,
            metricsByID: metricsMap,
            records: records,
            unit: .metric,
            weekCount: 17,
            now: sunday
        )

        XCTAssertEqual(records.weeklyDistanceMeters, 2500, accuracy: 0.01)
        XCTAssertEqual(grid.thisWeekSwimDays, 2)
        XCTAssertEqual(records.currentWeekStreak, 2)
    }

    func testCSSCalculationAndEdgeGuards() {
        let css = SwimAnalyticsEngine.computeCSS(time400Seconds: 450, time200Seconds: 215)
        XCTAssertNotNil(css)
        if let css {
            XCTAssertEqual(css.cssPacePer100Seconds, 117.5, accuracy: 0.01)
            XCTAssertLessThan(css.sprintMaxPace, css.thresholdMinPace)
            XCTAssertLessThan(css.thresholdMinPace, css.cssPacePer100Seconds)
            XCTAssertLessThan(css.cssPacePer100Seconds, css.thresholdMaxPace)
            XCTAssertLessThan(css.thresholdMaxPace, css.easyMinPace)
            XCTAssertLessThan(css.easyMinPace, css.easyMaxPace)
        }

        XCTAssertNil(SwimAnalyticsEngine.computeCSS(time400Seconds: 200, time200Seconds: 200))
        XCTAssertNil(SwimAnalyticsEngine.computeCSS(time400Seconds: 100, time200Seconds: 50))
    }

    func testSampleSwimDataAndFormatterSafety() {
        let sessions = SampleSwimData.buildSessions()
        XCTAssertEqual(sessions.count, 6)

        for session in sessions {
            let m = SwimAnalyticsEngine.analyze(session: session, allSessions: sessions)
            XCTAssertGreaterThan(m.totalDistanceMeters, 0)
            XCTAssertGreaterThan(m.activeDurationSeconds, 0)
            XCTAssertFalse(m.coachInsights.isEmpty)
        }

        let records = SwimAnalyticsEngine.computeRecords(sessions: sessions, unit: .metric)
        XCTAssertNotNil(records.bestAveragePacePer100Seconds)
        XCTAssertNotNil(records.bestSwolfOverall)
        XCTAssertNotNil(records.longestSwimMeters)
        XCTAssertFalse(records.prSessionIDs.isEmpty)

        XCTAssertEqual(SwimFormatters.formatPace(nil), "--:--")
        XCTAssertEqual(SwimFormatters.formatPace(.nan), "--:--")
        XCTAssertEqual(SwimFormatters.formatPace(.infinity), "--:--")
        XCTAssertEqual(SwimFormatters.formatLapTime(0), "--")
        XCTAssertEqual(SwimFormatters.formatLapTime(25.8), "25.8s")
        XCTAssertEqual(SwimFormatters.formatLapTime(65.4), "1:05.4")
        XCTAssertEqual(SwimFormatters.formatDuration(3665), "1h 01m")
    }

    func testUnitFormattingAndGearCSVRoundTrip() {
        XCTAssertEqual(SwimUnitSystem.imperial.formatShortPoolLength(22.86), "25 yd")
        XCTAssertEqual(SwimUnitSystem.metric.formatShortPoolLength(25.0), "25 m")

        let tags: [SwimGearTag] = [.fins, .paddles, .snorkel]
        let csv = SwimGearTag.encodeCSV(tags)
        XCTAssertEqual(SwimGearTag.decodeCSV(csv), tags)
        XCTAssertTrue(SwimGearTag.decodeCSV(nil).isEmpty)
    }

    func testSwimmerProfileTargetsAndRulerGoalBounds() {
        // Skill levels progress monotonically in pace and recommended monthly distance
        XCTAssertGreaterThan(SwimSkillLevel.beginner.targetPaceSecondsPer100m, SwimSkillLevel.intermediate.targetPaceSecondsPer100m)
        XCTAssertGreaterThan(SwimSkillLevel.intermediate.targetPaceSecondsPer100m, SwimSkillLevel.advanced.targetPaceSecondsPer100m)
        XCTAssertGreaterThan(SwimSkillLevel.advanced.targetPaceSecondsPer100m, SwimSkillLevel.competitive.targetPaceSecondsPer100m)
        XCTAssertLessThan(SwimSkillLevel.beginner.recommendedMonthlyMeters, SwimSkillLevel.competitive.recommendedMonthlyMeters)

        // 50m Olympic pool SWOLF range automatically scales up from 25m baseline
        let range25 = SwimSkillLevel.intermediate.targetSwolfRange(poolLengthMeters: 25)
        let range50 = SwimSkillLevel.intermediate.targetSwolfRange(poolLengthMeters: 50)
        XCTAssertEqual(range25, 38...45)
        XCTAssertGreaterThan(range50.lowerBound, range25.upperBound)

        // Ruler weekly-goal derivation formula for min (2,000m) and max (40,000m)
        let minWeekly = max(1_000.0, (2_000.0 / 4.0 / 250.0).rounded() * 250.0)
        let maxWeekly = max(1_000.0, (40_000.0 / 4.0 / 250.0).rounded() * 250.0)
        XCTAssertEqual(minWeekly, 1_000.0, accuracy: 0.01)
        XCTAssertEqual(maxWeekly, 10_000.0, accuracy: 0.01)
    }

    @MainActor
    func testSwimRepositoryDemoFallbackOverridesAndReset() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: ManualSwimRecord.self, SwimWorkoutOverride.self, configurations: config)
        let ctx = container.mainContext

        let repo = SwimRepository()

        // 1. Demo disabled + no records -> empty state (no crash, 0 sessions)
        repo.useDemoData = false
        XCTAssertTrue(repo.combinedSessions(manualRecords: [], overrides: []).isEmpty)

        // 2. Demo enabled + no records -> 6 realistic sample sessions
        repo.useDemoData = true
        let demoSessions = repo.combinedSessions(manualRecords: [], overrides: [])
        XCTAssertEqual(demoSessions.count, 6)
        XCTAssertTrue(demoSessions.allSatisfy { $0.source == .sample })

        // 3. When useDemoData is ON alongside manual records, Demo Mode honestly overlays samples; turning it OFF shows only real records
        let manual = ManualSwimRecord(distanceMeters: 500, activeDurationSeconds: 600, strokeStyle: .freestyle, effortRPE: 4, gearTags: [.fins])
        let mixedWithDemo = repo.combinedSessions(manualRecords: [manual], overrides: [])
        XCTAssertEqual(mixedWithDemo.count, 7)
        XCTAssertTrue(mixedWithDemo.contains(where: { $0.source == .manual }))
        XCTAssertTrue(mixedWithDemo.contains(where: { $0.source == .sample }))

        repo.useDemoData = false
        let manualOnly = repo.combinedSessions(manualRecords: [manual], overrides: [])
        XCTAssertEqual(manualOnly.count, 1)
        XCTAssertEqual(manualOnly[0].source, .manual)
        repo.useDemoData = true

        // 4. Non-destructive LapFixer override merges cleanly and reset restores original
        let target = demoSessions[0]
        let extraLap = SwimLap(index: 99, distanceMeters: 25, durationSeconds: 26, strokeCount: 12, strokeStyle: .freestyle, averageHeartRate: 150, isRest: false, isUserEdited: true)
        repo.saveOverride(
            for: target,
            poolLengthMeters: 25,
            laps: target.laps + [extraLap],
            notes: "Adjusted lap",
            effortRPE: 4,
            gearTags: [.paddles],
            in: ctx
        )
        let overridesAfterSave = try ctx.fetch(FetchDescriptor<SwimWorkoutOverride>())
        XCTAssertEqual(overridesAfterSave.count, 1)

        let merged = repo.combinedSessions(manualRecords: [], overrides: overridesAfterSave)
        let edited = try XCTUnwrap(merged.first(where: { $0.id == target.id }))
        XCTAssertTrue(edited.hasUserEdits)
        XCTAssertEqual(edited.laps.count, target.laps.count + 1)
        XCTAssertEqual(edited.notes, "Adjusted lap")
        XCTAssertEqual(edited.effortRPE, 4)
        XCTAssertEqual(edited.gearTags, [.paddles])

        repo.resetOverride(for: target.id, in: ctx)
        let overridesAfterReset = try ctx.fetch(FetchDescriptor<SwimWorkoutOverride>())
        XCTAssertTrue(overridesAfterReset.isEmpty)
    }

    func testCSVExporterProducesValidHeaderAndRows() throws {
        let sessions = SampleSwimData.buildSessions()
        let url = try XCTUnwrap(SwimCSVExporter.exportURL(sessions: sessions, unit: .metric))
        let content = try String(contentsOf: url, encoding: .utf8)
        let lines = content.split(separator: "\n")
        XCTAssertEqual(lines.count, sessions.count + 1)
        XCTAssertTrue(lines[0].contains("Date"))
    }

    func testEqualDistanceMultiStrokeTieBreakAndNoFalseFadeInsight() throws {
        // 200m Freestyle (4x50m) + 200m Breaststroke (4x50m) -> equal distance tie!
        let record = ManualSwimRecord(
            recordID: "tie-break-400",
            startDate: Date(),
            distanceMeters: 400,
            activeDurationSeconds: 600,
            restDurationSeconds: 120,
            poolLengthMeters: 50,
            strokeStyle: .freestyle,
            segments: [
                ManualSwimSegment(strokeStyle: .freestyle, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil),
                ManualSwimSegment(strokeStyle: .breaststroke, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil)
            ]
        )
        let session = record.toSwimSession()

        // Must deterministically select first-appearing stroke (.freestyle) across repeated analyses (zero dictionary order jitter!)
        for _ in 0..<25 {
            let m = SwimAnalyticsEngine.analyze(session: session)
            XCTAssertEqual(m.primaryStroke, .freestyle)
            XCTAssertEqual(m.strokeBreakdown.first?.style, .freestyle)
            let fadeTitle = NSLocalizedString("insight.fade_title", comment: "")
            XCTAssertFalse(m.coachInsights.contains(where: { $0.title == fadeTitle }), "Cross-stroke Freestyle->Breaststroke switch must not trigger false fade warning")
        }

        // Compact date omits current year to prevent navigation-bar & row ellipsis truncation
        var cal = Calendar.current
        cal.timeZone = .current
        let now = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 12)))
        let sameYearStr = SwimFormatters.formatCompactDate(now, now: now)
        XCTAssertFalse(sameYearStr.contains("2026"), "Current-year compact date must omit year to avoid truncation: \(sameYearStr)")
        let priorYear = try XCTUnwrap(cal.date(from: DateComponents(year: 2025, month: 11, day: 29, hour: 12)))
        let priorYearStr = SwimFormatters.formatCompactDate(priorYear, now: now)
        XCTAssertTrue(priorYearStr.contains("25"), "Prior-year compact date should include short year: \(priorYearStr)")
    }

    func testBestSwolfTracksTruePoolLengthForAccurateGrading() {
        let now = Date()
        let lap25 = SwimLap(index: 1, distanceMeters: 25, durationSeconds: 31, strokeCount: 14, strokeStyle: .freestyle, averageHeartRate: 145)
        let session25 = SwimSession(
            id: "pool-25-sw45",
            startDate: now,
            endDate: now.addingTimeInterval(600),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .manual,
            sourceName: "Manual",
            activeEnergyKcal: 200,
            averageHeartRate: 145,
            maxHeartRate: 160,
            heartRateZoneMinutes: [:],
            laps: [lap25],
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 25,
            rawDurationSeconds: 600
        )

        let records = SwimAnalyticsEngine.computeRecords(sessions: [session25], unit: .metric, now: now)
        XCTAssertEqual(records.bestSwolfOverall, 45)
        XCTAssertEqual(records.bestSwolfPoolLengthMeters ?? 0, 25.0, accuracy: 0.01)

        // SWOLF 45 in a 25m pool is Steady Rhythm (norm25 = 45), NOT mis-scaled as 50m Elite!
        let eval25 = SwolfSummary.evaluate(swolf: 45, poolLengthMeters: records.bestSwolfPoolLengthMeters ?? 25.0)
        XCTAssertEqual(eval25.normalized25m, 45.0, accuracy: 0.01)
        XCTAssertEqual(eval25.gradeLabel, NSLocalizedString("swolf.grade_steady", comment: ""))

        // SWOLF 80 in a 50m Olympic pool normalizes to 41.6 (Steady Rhythm)
        let eval50 = SwolfSummary.evaluate(swolf: 80, poolLengthMeters: 50.0)
        XCTAssertEqual(eval50.normalized25m, 80.0 * 0.52, accuracy: 0.01)
        XCTAssertEqual(eval50.gradeLabel, NSLocalizedString("swolf.grade_steady", comment: ""))
    }

    func testCoachDiagnosticsAttributionInflectionAerobicAndNextSet() {
        let now = Date()

        // 1. Stroke Catch Breakdown + Fatigue Inflection Point (pace slows >6% after lap 6 while strokes rise +3/lap)
        let catchBreakdownLaps: [SwimLap] = (1...12).map { i in
            let fatigued = i >= 7
            return SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: fatigued ? 31.0 : 26.0,
                strokeCount: fatigued ? 16 : 12,
                strokeStyle: .freestyle,
                averageHeartRate: 152,
                isRest: false
            )
        }
        let catchSession = SwimSession(
            id: "diag-catch",
            startDate: now,
            endDate: now.addingTimeInterval(350),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 210,
            averageHeartRate: 146,
            maxHeartRate: 162,
            heartRateZoneMinutes: [:],
            laps: catchBreakdownLaps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 300,
            rawDurationSeconds: 350
        )

        // Prior 30-day comparable-pace baseline at higher HR (154 bpm vs 146 bpm today -> aerobic gain!)
        let priorLaps: [SwimLap] = catchBreakdownLaps.map { lap in
            SwimLap(index: lap.index, distanceMeters: 25, durationSeconds: 28.5, strokeCount: 13, strokeStyle: .freestyle, averageHeartRate: 154)
        }
        let priorSession = SwimSession(
            id: "diag-prior",
            startDate: now.addingTimeInterval(-10 * 86_400),
            endDate: now.addingTimeInterval(-10 * 86_400 + 342),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 205,
            averageHeartRate: 154,
            maxHeartRate: 168,
            heartRateZoneMinutes: [:],
            laps: priorLaps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 300,
            rawDurationSeconds: 342
        )

        let catchMetrics = SwimAnalyticsEngine.analyze(session: catchSession, allSessions: [catchSession, priorSession], unit: .metric)
        let catchTitles = catchMetrics.coachInsights.map { $0.title }
        XCTAssertTrue(catchTitles.contains(NSLocalizedString("insight.catch_breakdown_title", comment: "")), "Must attribute slower pace + higher strokes to catch breakdown: \(catchTitles)")
        XCTAssertTrue(catchTitles.contains(NSLocalizedString("insight.inflection_title", comment: "")), "Must detect fatigue inflection point: \(catchTitles)")
        XCTAssertTrue(catchTitles.contains(NSLocalizedString("insight.aerobic_gain_title", comment: "")), "Must detect aerobic HR efficiency gain vs 30-day baseline: \(catchTitles)")
        XCTAssertEqual(catchMetrics.nextSwimFocus?.title, NSLocalizedString("next_focus.drill_title", comment: ""), "Stroke breakdown should recommend Golf Drill focus")

        // 2. Aerobic Cadence Fade (strokes/lap steady at 13, but slower duration -> SPM drops -> CSS endurance focus)
        let cadenceLaps: [SwimLap] = (1...12).map { i in
            let fatigued = i >= 7
            return SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: fatigued ? 31.5 : 25.5,
                strokeCount: 13,
                strokeStyle: .freestyle,
                averageHeartRate: 155,
                isRest: false
            )
        }
        let cadenceSession = SwimSession(
            id: "diag-cadence",
            startDate: now,
            endDate: now.addingTimeInterval(360),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 220,
            averageHeartRate: 155,
            maxHeartRate: 170,
            heartRateZoneMinutes: [:],
            laps: cadenceLaps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 300,
            rawDurationSeconds: 360
        )
        let cadenceMetrics = SwimAnalyticsEngine.analyze(session: cadenceSession, allSessions: [cadenceSession], unit: .imperial)
        XCTAssertTrue(cadenceMetrics.coachInsights.map { $0.title }.contains(NSLocalizedString("insight.cadence_fade_title", comment: "")))
        XCTAssertEqual(cadenceMetrics.nextSwimFocus?.title, NSLocalizedString("next_focus.css_title", comment: ""))
        XCTAssertTrue(cadenceMetrics.nextSwimFocus?.mainSet.contains("yd") == true, "Imperial next-swim focus must format in yards")
    }

    func testFITExporterProducesValidBinaryWithCRC16AndFixedLaps() throws {
        let start = Date(timeIntervalSince1970: 1_764_460_800) // 2025-11-30T00:00:00Z
        let laps: [SwimLap] = [
            SwimLap(index: 1, distanceMeters: 50, durationSeconds: 52.0, strokeCount: 22, strokeStyle: .freestyle, averageHeartRate: 148, isRest: false),
            SwimLap(index: 2, distanceMeters: 0, durationSeconds: 20.0, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: 120, isRest: true),
            SwimLap(index: 3, distanceMeters: 50, durationSeconds: 58.0, strokeCount: 18, strokeStyle: .breaststroke, averageHeartRate: 152, isRest: false),
        ]
        let session = SwimSession(
            id: "fit-test-50m",
            startDate: start,
            endDate: start.addingTimeInterval(130),
            isOpenWater: false,
            poolLengthMeters: 50,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 95,
            averageHeartRate: 145,
            maxHeartRate: 160,
            heartRateZoneMinutes: [:],
            laps: laps,
            notes: "",
            hasUserEdits: true,
            rawDistanceMeters: 100,
            rawDurationSeconds: 130
        )

        let data = SwimFITExporter.encode(session: session, unit: .metric)
        XCTAssertGreaterThan(data.count, 100)
        XCTAssertEqual(data[0], 14, "FIT 2.0 header size must be 14 bytes")
        XCTAssertEqual(data[1], 0x20, "FIT protocol version must be 2.0")
        XCTAssertEqual(String(data: data.subdata(in: 8..<12), encoding: .ascii), ".FIT", "FIT magic bytes must match '.FIT'")

        // Verify header CRC-16
        let storedHeaderCRC = UInt16(data[12]) | (UInt16(data[13]) << 8)
        XCTAssertEqual(storedHeaderCRC, SwimFITExporter.crc16(data.subdata(in: 0..<12)), "FIT header CRC-16 must validate")

        // Verify data size field matches payload length (excluding 14-byte header and 2-byte trailing CRC)
        let storedDataSize = UInt32(data[4]) | (UInt32(data[5]) << 8) | (UInt32(data[6]) << 16) | (UInt32(data[7]) << 24)
        XCTAssertEqual(Int(storedDataSize), data.count - 16, "FIT header dataSize must match payload byte length")

        // Verify trailing file CRC-16 matches both full prefix and records-only (FIT SDK invariant)
        let bodyWithoutTrailingCRC = data.subdata(in: 0..<(data.count - 2))
        let recordsOnly = data.subdata(in: 14..<(data.count - 2))
        let storedFileCRC = UInt16(data[data.count - 2]) | (UInt16(data[data.count - 1]) << 8)
        XCTAssertEqual(storedFileCRC, SwimFITExporter.crc16(bodyWithoutTrailingCRC), "FIT trailing file CRC-16 must validate")
        XCTAssertEqual(storedFileCRC, SwimFITExporter.crc16(recordsOnly), "Header+Records CRC must equal Records-only CRC")

        // Verify temp file export creates a real .fit file on disk
        let url = try XCTUnwrap(SwimFITExporter.exportURL(session: session, unit: .metric))
        XCTAssertEqual(url.pathExtension, "fit")
        let diskBytes = try Data(contentsOf: url)
        XCTAssertEqual(diskBytes, data)
    }

    @MainActor
    func testPostLapFixerConsistencyAcrossRecordsCSVAndFIT() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: ManualSwimRecord.self, SwimWorkoutOverride.self, configurations: config)
        let ctx = container.mainContext

        let repo = SwimRepository()
        repo.useDemoData = true
        let baseSessions = repo.combinedSessions(manualRecords: [], overrides: [])
        let target = try XCTUnwrap(baseSessions.first) // sample-swim-01 (activeEnergyKcal = 365, pool = 25m)

        // Apply a Lap Fixer override: pool length corrected to 50m and 5 active laps = 250m
        let fixedLaps: [SwimLap] = (1...5).map { i in
            SwimLap(index: i, distanceMeters: 50, durationSeconds: 50, strokeCount: 24, strokeStyle: .freestyle, averageHeartRate: 144, isRest: false, isUserEdited: true)
        }
        repo.saveOverride(
            for: target,
            poolLengthMeters: 50,
            laps: fixedLaps,
            notes: "Fixed 50m pool",
            effortRPE: 3,
            gearTags: [],
            in: ctx
        )
        let overrides = try ctx.fetch(FetchDescriptor<SwimWorkoutOverride>())
        let resolved = repo.combinedSessions(manualRecords: [], overrides: overrides)
        let fixedSession = try XCTUnwrap(resolved.first(where: { $0.id == target.id }))
        XCTAssertTrue(fixedSession.hasUserEdits)
        XCTAssertEqual(fixedSession.poolLengthMeters, 50, accuracy: 0.01)

        // 1. PRs / Records reflect corrected 250m & 50m pool length consistently when scoped to this session
        let records = SwimAnalyticsEngine.computeRecords(sessions: [fixedSession], unit: .metric, now: fixedSession.startDate)
        XCTAssertEqual(records.longestSwimMeters ?? 0, 250, accuracy: 0.01)
        XCTAssertEqual(records.lapRecordsPoolLengthMeters ?? 0, 50, accuracy: 0.01)

        // 2. CSV reflects corrected 250m distance AND Calories(kcal) column (365 kcal)
        let csvURL = try XCTUnwrap(SwimCSVExporter.exportURL(sessions: [fixedSession], unit: .metric))
        let csvText = try String(contentsOf: csvURL, encoding: .utf8)
        XCTAssertTrue(csvText.contains("Calories(kcal)"), "CSV header must include Calories(kcal)")
        XCTAssertTrue(csvText.contains(",250,"), "CSV row must export post-Lap-Fixer 250m distance")
        XCTAssertTrue(csvText.contains(",365,"), "CSV row must export 365 kcal")

        // 3. FIT binary encodes corrected 250m distance (25000 cm = 0x000061A8 LE) & 50m pool (5000 cm = 0x1388 LE)
        let fitBytes = SwimFITExporter.encode(session: fixedSession, unit: .metric)
        let expectedDistBytes = Data([0xA8, 0x61, 0x00, 0x00])
        let expectedPoolBytes = Data([0x88, 0x13])
        XCTAssertNotNil(fitBytes.range(of: expectedDistBytes), "FIT binary must encode post-Lap-Fixer 250m distance")
        XCTAssertNotNil(fitBytes.range(of: expectedPoolBytes), "FIT binary must encode post-Lap-Fixer 50m pool length")
    }

    // MARK: - 8. Observability, HealthKit 5.1.3 Privacy Scrubber & Screen Dwell Tracker

    func testTelemetryPayloadPrivacyHealthKitFirewallAndQASuppression() {
        XCTAssertTrue(LapTelemetry.isSuppressedForTesting)

        let payload = LapTelemetry.buildPayload(
            event: "healthkit_sync_completed",
            properties: [
                "user_initiated": true,
                "workout_count_bucket": LapTelemetry.countBucket(12),
                // Forbidden HealthKit & PII keys MUST be dropped before leaving device
                "heart_rate": 152,
                "swolf": 38,
                "pace": 92.5,
                "distance_meters": 1500,
                "calories": 365,
                "workout_id": "550E8400-E29B-41D4-A716-446655440000",
                "email": "swimmer@example.com",
                "bad_nan": Double.nan,
                "bad_inf": Double.infinity
            ],
            distinctID: "anon-test-01",
            apiKey: "phc_test"
        )

        XCTAssertTrue(JSONSerialization.isValidJSONObject(payload), "Payload must always be valid JSON")
        XCTAssertEqual(payload["event"] as? String, "healthkit_sync_completed")
        XCTAssertEqual(payload["distinct_id"] as? String, "anon-test-01")

        let props = payload["properties"] as? [String: Any]
        XCTAssertEqual(props?["$process_person_profile"] as? Bool, false)
        XCTAssertEqual(props?["app"] as? String, "lappulse")
        XCTAssertEqual(props?["user_initiated"] as? Bool, true)
        XCTAssertEqual(props?["workout_count_bucket"] as? String, "6-20")

        for forbidden in ["heart_rate", "swolf", "pace", "distance_meters", "calories", "workout_id", "email"] {
            XCTAssertNil(props?[forbidden], "Forbidden HealthKit/PII key '\(forbidden)' leaked into telemetry payload!")
        }

        XCTAssertEqual(LapTelemetry.countBucket(0), "0")
        XCTAssertEqual(LapTelemetry.countBucket(3), "1-5")
        XCTAssertEqual(LapTelemetry.countBucket(25), "21-50")
        XCTAssertEqual(LapTelemetry.countBucket(80), "51+")
    }

    func testObservabilityScrubberAndConfigSanitization() {
        XCTAssertNil(LapObservability.sanitizedConfigValue(nil))
        XCTAssertNil(LapObservability.sanitizedConfigValue(""))
        XCTAssertNil(LapObservability.sanitizedConfigValue("$(SENTRY_DSN)"))
        XCTAssertEqual(
            LapObservability.sanitizedConfigValue(" https://abc@o1.ingest.sentry.io/2 "),
            "https://abc@o1.ingest.sentry.io/2"
        )

        let raw = "Sync failed for swimmer@example.com workout 550e8400-e29b-41d4-a716-446655440000?token=secret123"
        let scrubbed = LapObservability.scrubSensitive(raw)
        XCTAssertFalse(scrubbed.contains("swimmer@example.com"))
        XCTAssertFalse(scrubbed.contains("550e8400"))
        XCTAssertFalse(scrubbed.contains("secret123"))

        let attrs = LapObservability.sanitizeAttributes([
            "screen": "swim_detail",
            "heart_rate": "155",
            "swolf": "39"
        ], category: "nav")
        XCTAssertEqual(attrs["screen"], "swim_detail")
        XCTAssertEqual(attrs["app"], "lappulse")
        XCTAssertNil(attrs["heart_rate"])
        XCTAssertNil(attrs["swolf"])
    }

    @MainActor
    func testScreenDwellTrackerTimingDebounceAndBackgroundFlush() {
        let tracker = LapDwellTracker.shared
        tracker.resetForTesting()

        // Sub-300ms bounce is suppressed
        tracker.enterScreen("pool_hub", now: 100.0)
        XCTAssertNil(tracker.leaveScreen("pool_hub", now: 100.2))

        // Normal dwell computes exact 0.1s-rounded duration; duplicate enterScreen must NOT reset startedAt
        tracker.enterScreen("swim_detail", now: 200.0)
        tracker.enterScreen("swim_detail", now: 210.0)
        let dwell = tracker.leaveScreen("swim_detail", now: 214.37)
        XCTAssertEqual(dwell ?? 0, 14.4, accuracy: 0.01)

        // Transient .inactive -> .active (e.g. StoreKit sheet / HealthKit alert) must preserve ongoing dwell
        tracker.onAppForegrounded(now: 300.0)
        tracker.switchRootTab(to: "records_trends", now: 300.0)
        tracker.onAppForegrounded(now: 305.0) // transient return without backgrounding
        let afterInactive = tracker.leaveScreen("records_trends", now: 312.5)
        XCTAssertEqual(afterInactive ?? 0, 12.5, accuracy: 0.01)

        // Background flush resets start time so lock-screen time is excluded upon resume
        tracker.switchRootTab(to: "pool_hub", now: 320.0)
        tracker.onAppBackgrounded(now: 332.5)
        // Resume 1 hour later -> leave 4 seconds after resume -> dwell must be ~4.0s, NOT 3604s!
        tracker.onAppForegrounded(now: 3932.5)
        let resumedDwell = tracker.leaveScreen("pool_hub", now: 3936.5)
        XCTAssertEqual(resumedDwell ?? 0, 4.0, accuracy: 0.01)

        // Upper clamp protects against bogus durations
        XCTAssertEqual(tracker.clampDwell(99_999), 14_400.0, accuracy: 0.01)
        tracker.resetForTesting()
    }

    @MainActor
    func testBetaFeedbackValidationCooldownAndPrivacyFirewall() {
        // Rejects empty or <3-char messages
        XCTAssertNil(LapFeedbackValidator.validate(category: .wish, rawMessage: "  hi ", rawNickname: nil, originScreen: "pool_hub"))

        // Formats valid feedback with category, origin screen, version & bounded nickname
        let longNick = String(repeating: "泳", count: 60)
        let valid = LapFeedbackValidator.validate(
            category: .wish,
            rawMessage: "  Add 25m / 50m quick switch  ",
            rawNickname: "  \(longNick)  ",
            originScreen: "pool_hub",
            appVersion: "1.0.0",
            buildNumber: "18"
        )
        XCTAssertEqual(valid?.formattedMessage, "[wish] [screen:pool_hub] [v1.0.0+18] Add 25m / 50m quick switch")
        XCTAssertEqual(valid?.cleanedNickname?.count, LapFeedbackValidator.maxNicknameLength)

        // Blank nickname collapses cleanly to nil (anonymous by default)
        let anon = LapFeedbackValidator.validate(
            category: .bug,
            rawMessage: "Chart clipped on SE",
            rawNickname: "   ",
            originScreen: "records_trends",
            appVersion: "1.0.0",
            buildNumber: "18"
        )
        XCTAssertNil(anon?.cleanedNickname)
        XCTAssertEqual(anon?.formattedMessage, "[bug] [screen:records_trends] [v1.0.0+18] Chart clipped on SE")

        // Cooldown enforcement (30s)
        LapObservability.resetFeedbackCooldownForTesting()
        XCTAssertEqual(
            LapObservability.submitUserFeedback(category: .ux, message: "Love the new pool theme", nickname: "@TestSwimmer", originScreen: "settings", now: 100.0),
            .sent
        )
        XCTAssertEqual(
            LapObservability.submitUserFeedback(category: .ux, message: "Duplicate tap", nickname: nil, originScreen: "settings", now: 105.0),
            .cooldown(remainingSeconds: 25)
        )
        XCTAssertEqual(
            LapObservability.submitUserFeedback(category: .ux, message: "After cooldown window", nickname: nil, originScreen: "settings", now: 131.0),
            .sent
        )
        LapObservability.resetFeedbackCooldownForTesting()

        // PostHog privacy firewall drops raw feedback text & nickname if ever passed accidentally
        let payload = LapTelemetry.buildPayload(
            event: "feedback_submitted",
            properties: [
                "category": "wish",
                "origin_screen": "pool_hub",
                "has_nickname": true,
                "nickname": "@SwimmerA",
                "feedback_message": "Secret note"
            ],
            distinctID: "anon-feedback-test",
            apiKey: "phc_test"
        )
        let props = payload["properties"] as? [String: Any]
        XCTAssertEqual(props?["category"] as? String, "wish")
        XCTAssertNil(props?["nickname"])
        XCTAssertNil(props?["feedback_message"])
    }

    func testDetailAndListDateTimeFormattersIncludeTimeAndHandleShortDuration() {
        var comps = DateComponents()
        comps.year = 2024
        comps.month = 9
        comps.day = 15
        comps.hour = 19
        comps.minute = 20
        let cal = Calendar.current
        let start = cal.date(from: comps)!
        let end = start.addingTimeInterval(46 * 60) // 20:06

        let rangeStr = SwimFormatters.formatDetailDateTimeRange(start: start, end: end)
        XCTAssertTrue(rangeStr.contains("·"), "Detail header must separate date and time range")
        XCTAssertTrue(rangeStr.contains("–"), "Detail header must show start–end time range when >= 60s")
        XCTAssertTrue(rangeStr.contains("19:20") || rangeStr.contains("7:20"), "Start time must be visible")

        let zeroRange = SwimFormatters.formatDetailDateTimeRange(start: start, end: start)
        XCTAssertFalse(zeroRange.contains("–"), "Zero-duration swim should omit redundant end time")

        let compactDT = SwimFormatters.formatCompactDateTime(start, now: end)
        XCTAssertTrue(compactDT.contains("19:20") || compactDT.contains("7:20"), "List row compact date-time must show start time")
    }

    func testSwimPeriodEngineMonthQuarterYearAggregationAndMonthlyGrouping() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        func makeSession(id: String, year: Int, month: Int, day: Int, meters: Double, kcal: Double = 300) -> SwimSession {
            let start = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 19, minute: 0))!
            let lapCount = max(1, Int((meters / 25.0).rounded()))
            let laps = (1...lapCount).map { i in
                SwimLap(index: i, distanceMeters: 25, durationSeconds: 26, strokeCount: 12, strokeStyle: .freestyle, averageHeartRate: 150)
            }
            return SwimSession(
                id: id,
                startDate: start,
                endDate: start.addingTimeInterval(Double(lapCount) * 26),
                isOpenWater: false,
                poolLengthMeters: 25,
                source: .appleWatch,
                sourceName: "Apple Watch",
                activeEnergyKcal: kcal,
                averageHeartRate: 150,
                maxHeartRate: 165,
                heartRateZoneMinutes: [:],
                laps: laps,
                notes: "",
                hasUserEdits: false,
                rawDistanceMeters: meters,
                rawDurationSeconds: Double(lapCount) * 26
            )
        }

        let sSep1 = makeSession(id: "sep1", year: 2024, month: 9, day: 15, meters: 1200, kcal: 438)
        let sSep2 = makeSession(id: "sep2", year: 2024, month: 9, day: 20, meters: 800, kcal: 262)
        let sAug1 = makeSession(id: "aug1", year: 2024, month: 8, day: 10, meters: 1500, kcal: 400)
        let sJan1 = makeSession(id: "jan1", year: 2024, month: 1, day: 5, meters: 1000, kcal: 300)
        let all = [sSep2, sSep1, sAug1, sJan1]
        let now = cal.date(from: DateComponents(year: 2025, month: 12, day: 4))!

        // 1. Historical Month (Sep 2024): 2 sessions, 2,000 m, 700 kcal
        let sepAnchor = cal.date(from: DateComponents(year: 2024, month: 9, day: 1))!
        let sepSum = SwimPeriodEngine.summarize(
            sessions: all, metricsByID: [:], kind: .month, referenceDate: sepAnchor,
            monthlyGoalMeters: 10_000, unit: .metric, now: now, calendar: cal
        )
        XCTAssertEqual(sepSum.sessionCount, 2)
        XCTAssertEqual(sepSum.totalDistanceMeters, 2000, accuracy: 0.01)
        XCTAssertEqual(sepSum.totalCaloriesKcal, 700, accuracy: 0.01)
        XCTAssertFalse(sepSum.isCurrentPeriod)
        XCTAssertTrue(sepSum.canStepForward)
        XCTAssertEqual(sepSum.buckets.count, 2)

        // 2. Historical Quarter (2024 Q3 = Jul/Aug/Sep): 3 sessions, 3,500 m, 3 month buckets
        let q3Sum = SwimPeriodEngine.summarize(
            sessions: all, metricsByID: [:], kind: .quarter, referenceDate: sepAnchor,
            monthlyGoalMeters: 10_000, unit: .metric, now: now, calendar: cal
        )
        XCTAssertEqual(q3Sum.sessionCount, 3)
        XCTAssertEqual(q3Sum.totalDistanceMeters, 3500, accuracy: 0.01)
        XCTAssertEqual(q3Sum.goalMeters, 30_000, accuracy: 0.01)
        XCTAssertEqual(q3Sum.buckets.count, 3)
        XCTAssertEqual(q3Sum.buckets[0].distanceMeters, 0, accuracy: 0.01)
        XCTAssertEqual(q3Sum.buckets[1].distanceMeters, 1500, accuracy: 0.01)
        XCTAssertEqual(q3Sum.buckets[2].distanceMeters, 2000, accuracy: 0.01)

        // 3. Full Year (2024): 4 sessions, 4,500 m, 12 month buckets
        let y2024Sum = SwimPeriodEngine.summarize(
            sessions: all, metricsByID: [:], kind: .year, referenceDate: sepAnchor,
            monthlyGoalMeters: 10_000, unit: .metric, now: now, calendar: cal
        )
        XCTAssertEqual(y2024Sum.sessionCount, 4)
        XCTAssertEqual(y2024Sum.totalDistanceMeters, 4500, accuracy: 0.01)
        XCTAssertEqual(y2024Sum.goalMeters, 120_000, accuracy: 0.01)
        XCTAssertEqual(y2024Sum.buckets.count, 12)
        XCTAssertEqual(y2024Sum.buckets[0].distanceMeters, 1000, accuracy: 0.01) // Jan
        XCTAssertEqual(y2024Sum.buckets[8].distanceMeters, 2000, accuracy: 0.01) // Sep

        // 4. Stepping forward clamps cleanly at current period (never steps into future)
        let clamped = SwimPeriodEngine.steppedDate(from: now, kind: .month, delta: 3, now: now, calendar: cal)
        XCTAssertEqual(cal.component(.year, from: clamped), 2025)
        XCTAssertEqual(cal.component(.month, from: clamped), 12)

        // 5. Monthly log grouping orders newest month first with accurate totals
        let sections = SwimPeriodEngine.groupByMonth(sessions: all, metricsByID: [:], unit: .metric, calendar: cal)
        XCTAssertEqual(sections.map(\.id), ["2024-09", "2024-08", "2024-01"])
        XCTAssertEqual(sections[0].sessions.count, 2)
        XCTAssertEqual(sections[0].totalDistanceMeters, 2000, accuracy: 0.01)
    }

    func testGoalDrivenDashboardLayoutCustomizationMatrix() {
        // 1. Habit focus pins Heatmap Grid first, hides header SWOLF jargon, surfaces calories/HR chips first
        let habit = SwimDashboardLayoutConfig.resolve(goal: .habit, skillLevel: .beginner, device: .appleWatch)
        XCTAssertEqual(habit.sectionOrder, [.habitGrid, .latestDebrief, .volumeTrend])
        XCTAssertFalse(habit.showsSwolfInHeader)
        XCTAssertFalse(habit.prefersManualEntry)
        XCTAssertEqual(habit.defaultDetailChartMode, 0)
        XCTAssertEqual(habit.detailChipOrder.first, .calories)

        // 2. Fitness focus highlights latest calorie debrief -> habit consistency -> volume, hides SWOLF in header
        let fitness = SwimDashboardLayoutConfig.resolve(goal: .fitness, skillLevel: .intermediate, device: .poolManual)
        XCTAssertEqual(fitness.sectionOrder, [.latestDebrief, .habitGrid, .volumeTrend])
        XCTAssertFalse(fitness.showsSwolfInHeader)
        XCTAssertTrue(fitness.prefersManualEntry, "Manual-only device must prefer manual swim entry CTA")
        XCTAssertEqual(fitness.detailChipOrder, [.calories, .heartRate, .swolf, .dps])

        // 3. Pace & SWOLF focus surfaces SWOLF in header, defaults detail chart to SWOLF (1), leads with SWOLF + DPS chips
        let pace = SwimDashboardLayoutConfig.resolve(goal: .paceAndSwolf, skillLevel: .advanced, device: .appleWatch)
        XCTAssertEqual(pace.sectionOrder, [.latestDebrief, .volumeTrend, .habitGrid])
        XCTAssertTrue(pace.showsSwolfInHeader)
        XCTAssertEqual(pace.defaultDetailChartMode, 1)
        XCTAssertEqual(pace.detailChipOrder, [.swolf, .dps, .heartRate, .calories])

        // 4. Triathlon focus pins Volume Trend first, defaults detail chart to Pace (0), adapts SWOLF visibility by skill level
        let triAdv = SwimDashboardLayoutConfig.resolve(goal: .triathlon, skillLevel: .competitive, device: .garmin)
        XCTAssertEqual(triAdv.sectionOrder, [.volumeTrend, .latestDebrief, .habitGrid])
        XCTAssertTrue(triAdv.showsSwolfInHeader)
        XCTAssertEqual(triAdv.defaultDetailChartMode, 0)
        XCTAssertEqual(triAdv.detailChipOrder.first, .heartRate)

        let triBeg = SwimDashboardLayoutConfig.resolve(goal: .triathlon, skillLevel: .beginner, device: .garmin)
        XCTAssertFalse(triBeg.showsSwolfInHeader, "Beginner triathlon profile should keep header jargon minimal")
    }

    func testPhysicalPoolLengthFormattingPreservesRealPoolDimensions() {
        // Real pools are built to fixed dimensions: never convert 25m -> 27.3 yd or 50m -> 54.7 yd
        XCTAssertEqual(SwimUnitSystem.imperial.formatShortPoolLength(25.0), "25 m")
        XCTAssertEqual(SwimUnitSystem.imperial.formatShortPoolLength(50.0), "50 m")
        XCTAssertEqual(SwimUnitSystem.imperial.formatShortPoolLength(22.86), "25 yd")
        XCTAssertEqual(SwimUnitSystem.metric.formatShortPoolLength(25.0), "25 m")
        XCTAssertEqual(SwimUnitSystem.metric.formatShortPoolLength(50.0), "50 m")
        XCTAssertEqual(SwimUnitSystem.metric.formatShortPoolLength(22.86), "25 yd")

        // Clean round imperial monthly goals (12,000 yd instead of 13,123 yd)
        let imperialGoalMeters = SwimSkillLevel.intermediate.recommendedMonthlyMeters(for: .imperial)
        XCTAssertEqual(SwimUnitSystem.imperial.formatDistance(imperialGoalMeters), "12,000 yd")
        let metricGoalMeters = SwimSkillLevel.intermediate.recommendedMonthlyMeters(for: .metric)
        XCTAssertEqual(SwimUnitSystem.metric.formatDistance(metricGoalMeters), "12,000 m")
    }

    func testSwolfOutlierGuardrailsRejectGlitchesAndUnpausedRests() {
        // 50m Olympic pool valid range: 45...240
        XCTAssertEqual(SwimAnalyticsEngine.validSwolfRange(poolLengthMeters: 50.0), 45...240)
        // 25m / 25yd short pool valid range: 22...160
        XCTAssertEqual(SwimAnalyticsEngine.validSwolfRange(poolLengthMeters: 25.0), 22...160)
        XCTAssertEqual(SwimAnalyticsEngine.validSwolfRange(poolLengthMeters: 22.86), 22...160)

        let glitchLap = SwimLap(index: 0, distanceMeters: 50, durationSeconds: 10, strokeCount: 5, strokeStyle: .freestyle) // SWOLF 15
        let normalLap1 = SwimLap(index: 1, distanceMeters: 50, durationSeconds: 50, strokeCount: 38, strokeStyle: .freestyle) // SWOLF 88
        let normalLap2 = SwimLap(index: 2, distanceMeters: 50, durationSeconds: 52, strokeCount: 40, strokeStyle: .freestyle) // SWOLF 92
        let unpausedRestLap = SwimLap(index: 3, distanceMeters: 50, durationSeconds: 444, strokeCount: 40, strokeStyle: .mixed) // SWOLF 484

        let now = Date()
        let session = SwimSession(
            id: "outlier-test",
            startDate: now,
            endDate: now.addingTimeInterval(556),
            isOpenWater: false,
            poolLengthMeters: 50,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 200,
            averageHeartRate: 135,
            maxHeartRate: 150,
            heartRateZoneMinutes: [:],
            laps: [glitchLap, normalLap1, normalLap2, unpausedRestLap],
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 200,
            rawDurationSeconds: 556
        )

        let metrics = SwimAnalyticsEngine.analyze(session: session, allSessions: [session], unit: .metric)
        XCTAssertEqual(metrics.bestLapSwolf, 88, "Glitch lap SWOLF 15 must be excluded")
        XCTAssertEqual(metrics.averageSwolf ?? 0, 90.0, accuracy: 0.01, "Both SWOLF 15 and 484 must be excluded from session average")

        let records = SwimAnalyticsEngine.computeRecords(sessions: [session], unit: .metric)
        XCTAssertEqual(records.bestSwolfOverall, 88, "PR best SWOLF must exclude SWOLF 15 glitch")
    }

    func testRecommendedAnchorDateSnapsToLatestHistoricalSessionWhenCurrentPeriodEmpty() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let oct2024 = cal.date(from: DateComponents(year: 2024, month: 10, day: 15, hour: 12))!
        let dec2026 = cal.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 12))!

        let historicalSession = SwimSession(
            id: "hist-1",
            startDate: oct2024,
            endDate: oct2024.addingTimeInterval(1800),
            isOpenWater: false,
            poolLengthMeters: 50,
            source: .appleWatch,
            sourceName: "Apple Watch",
            activeEnergyKcal: 350,
            averageHeartRate: 140,
            maxHeartRate: 155,
            heartRateZoneMinutes: [:],
            laps: [],
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 1000,
            rawDurationSeconds: 1800
        )

        let snapped = SwimPeriodEngine.recommendedAnchorDate(
            sessions: [historicalSession],
            kind: .month,
            currentAnchor: dec2026,
            calendar: cal
        )
        XCTAssertEqual(cal.component(.year, from: snapped), 2024)
        XCTAssertEqual(cal.component(.month, from: snapped), 10)

        let stayed = SwimPeriodEngine.recommendedAnchorDate(
            sessions: [historicalSession],
            kind: .month,
            currentAnchor: oct2024,
            calendar: cal
        )
        XCTAssertEqual(cal.component(.year, from: stayed), 2024)
        XCTAssertEqual(cal.component(.month, from: stayed), 10)
    }
}
