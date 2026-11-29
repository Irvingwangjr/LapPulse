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
}
