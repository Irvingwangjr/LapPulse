import Foundation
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
        // Breaststroke relativeTimeWeight (1.24) > Freestyle (1.00) -> slower lap duration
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

        // Monday + Friday are in this ISO week (2500m, 2 days); previous Sunday is LAST week!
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

        // Invalid inputs must safely return nil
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
        XCTAssertNotNil(records.fastest100PaceSeconds)
        XCTAssertNotNil(records.bestSwolfOverall)
        XCTAssertNotNil(records.longestSwimMeters)
        XCTAssertFalse(records.prSessionIDs.isEmpty)

        // Formatter defensive edge cases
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
}
