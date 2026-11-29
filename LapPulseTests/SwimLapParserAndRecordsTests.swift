import Foundation
import XCTest
@testable import LapPulse

final class SwimLapParserAndRecordsTests: XCTestCase {

    // MARK: - Helpers

    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    /// One 25 m length every 25 s starting at `offset`, with matching per-length
    /// distance (25 m) and stroke (12) samples, like an Apple Watch pool swim.
    private func lengths(
        count: Int,
        offset: Double = 0,
        lengthSeconds: Double = 25,
        meters: Double = 25
    ) -> (events: [SwimWorkoutEventInput], strokes: [SwimQuantitySampleInput], distance: [SwimQuantitySampleInput]) {
        var events: [SwimWorkoutEventInput] = []
        var strokes: [SwimQuantitySampleInput] = []
        var distance: [SwimQuantitySampleInput] = []
        for i in 0..<count {
            let s = at(offset + Double(i) * lengthSeconds)
            let e = at(offset + Double(i + 1) * lengthSeconds)
            events.append(SwimWorkoutEventInput(kind: .lap, start: s, end: e, strokeStyleRaw: nil))
            strokes.append(SwimQuantitySampleInput(start: s, end: e, value: 12))
            distance.append(SwimQuantitySampleInput(start: s, end: e, value: meters))
        }
        return (events, strokes, distance)
    }

    private func parse(
        _ events: [SwimWorkoutEventInput],
        strokes: [SwimQuantitySampleInput],
        distance: [SwimQuantitySampleInput],
        lapLength: Double = 25
    ) -> [SwimLap] {
        SwimLapParser.buildLaps(
            events: events,
            strokeSamples: strokes,
            distanceSamples: distance,
            heartRateSamples: [],
            lapLengthMeters: lapLength,
            mapStrokeStyle: { _ in .freestyle }
        )
    }

    private func session(
        id: String,
        daysAgo: Double,
        pool: Double,
        openWater: Bool = false,
        laps: [SwimLap]
    ) -> SwimSession {
        let start = Date().addingTimeInterval(-daysAgo * 86_400)
        let dist = laps.reduce(0) { $0 + $1.distanceMeters }
        let dur = laps.reduce(0) { $0 + $1.durationSeconds }
        return SwimSession(
            id: id,
            startDate: start,
            endDate: start.addingTimeInterval(dur),
            isOpenWater: openWater,
            poolLengthMeters: pool,
            source: .manual,
            sourceName: "Manual",
            activeEnergyKcal: 200,
            averageHeartRate: nil,
            maxHeartRate: nil,
            heartRateZoneMinutes: [:],
            laps: laps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: dist,
            rawDurationSeconds: dur
        )
    }

    private func laps(count: Int, meters: Double, seconds: Double, strokes: Int, style: SwimStrokeStyle = .freestyle) -> [SwimLap] {
        (1...count).map {
            SwimLap(index: $0, distanceMeters: meters, durationSeconds: seconds, strokeCount: strokes, strokeStyle: style, averageHeartRate: nil)
        }
    }

    // MARK: - SwimLapParser

    func testLapsAndSegmentsMixedDoesNotDoubleCountDistance() {
        // Set 1: 4 lengths (0–100 s), rest, Set 2: 4 lengths (130–230 s)
        let set1 = lengths(count: 4, offset: 0)
        let set2 = lengths(count: 4, offset: 130)
        let segments = [
            SwimWorkoutEventInput(kind: .segment, start: at(0), end: at(100), strokeStyleRaw: nil),
            SwimWorkoutEventInput(kind: .segment, start: at(130), end: at(230), strokeStyleRaw: nil)
        ]
        // Shuffle order to ensure the parser sorts by start date.
        let events = (segments + set2.events + set1.events).shuffled()

        let result = parse(
            events,
            strokes: set1.strokes + set2.strokes,
            distance: set1.distance + set2.distance
        )

        XCTAssertEqual(result.count, 8, "Only .lap events should become laps when present")
        XCTAssertEqual(result.reduce(0) { $0 + $1.distanceMeters }, 200, accuracy: 0.01)
        XCTAssertEqual(result.reduce(0) { $0 + ($1.strokeCount ?? 0) }, 96)
        XCTAssertEqual(result.map(\.index), Array(1...8))
        XCTAssertTrue(result.allSatisfy { $0.swolf == 37 })
        XCTAssertEqual(result.first?.durationSeconds ?? 0, 25, accuracy: 0.01)
    }

    func testLapsOnly() {
        let set = lengths(count: 3)
        let result = parse(set.events, strokes: set.strokes, distance: set.distance)
        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result.reduce(0) { $0 + $1.distanceMeters }, 75, accuracy: 0.01)
        XCTAssertTrue(result.allSatisfy { $0.strokeCount == 12 && !$0.isRest })
    }

    func testSegmentsOnlyFallback() {
        // Writer that records only set-level segments (2 sets × 2 lengths).
        let set1 = lengths(count: 2, offset: 0)
        let set2 = lengths(count: 2, offset: 80)
        let segments = [
            SwimWorkoutEventInput(kind: .segment, start: at(0), end: at(50), strokeStyleRaw: nil),
            SwimWorkoutEventInput(kind: .segment, start: at(80), end: at(130), strokeStyleRaw: nil),
            SwimWorkoutEventInput(kind: .other, start: at(50), end: at(80), strokeStyleRaw: nil)
        ]
        let result = parse(
            segments,
            strokes: set1.strokes + set2.strokes,
            distance: set1.distance + set2.distance
        )
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result[0].distanceMeters, 50, accuracy: 0.01)
        XCTAssertEqual(result[1].distanceMeters, 50, accuracy: 0.01)
        XCTAssertEqual(result[0].strokeCount, 24)
        XCTAssertEqual(result[0].durationSeconds, 50, accuracy: 0.01)
    }

    func testNoLapOrSegmentEventsReturnsEmptyForCallerFallback() {
        let events = [SwimWorkoutEventInput(kind: .other, start: at(0), end: at(10), strokeStyleRaw: nil)]
        XCTAssertTrue(parse(events, strokes: [], distance: []).isEmpty)
        XCTAssertTrue(SwimLapParser.selectLapEvents([]).isEmpty)
    }

    // MARK: - Pool-length-aware records

    func testLapRecordsUseMostCommonPoolLength() {
        // 3 × 50 m pool sessions (dominant) and 1 × 25 m session whose laps are
        // naturally "faster" and lower-SWOLF just because the pool is shorter.
        let sessions = [
            session(id: "lc-1", daysAgo: 1, pool: 50, laps: laps(count: 4, meters: 50, seconds: 40, strokes: 22)), // SWOLF 62
            session(id: "lc-2", daysAgo: 3, pool: 50, laps: laps(count: 4, meters: 50, seconds: 38, strokes: 21)), // SWOLF 59
            session(id: "lc-3", daysAgo: 5, pool: 50, laps: laps(count: 4, meters: 50, seconds: 42, strokes: 23)), // SWOLF 65
            session(id: "sc-1", daysAgo: 2, pool: 25, laps: laps(count: 8, meters: 25, seconds: 18, strokes: 10))  // SWOLF 28
        ]

        let records = SwimAnalyticsEngine.computeRecords(sessions: sessions, unit: .metric)

        XCTAssertEqual(records.lapRecordsPoolLengthMeters ?? 0, 50, accuracy: 0.01)
        XCTAssertEqual(records.bestSwolfOverall, 59)
        XCTAssertEqual(records.bestSwolfSessionID, "lc-2")
        XCTAssertEqual(records.bestSwolfByStroke[.freestyle], 59)
        XCTAssertEqual(records.fastestLapSeconds ?? 0, 38, accuracy: 0.01)
        XCTAssertEqual(records.fastestLapMeters ?? 0, 50, accuracy: 0.01)
        XCTAssertEqual(records.fastestLapSessionID, "lc-2")

        // Best average pace is per-100 and still compares every session.
        // 25 m session: 200 m in 144 s = 72 s/100 m.
        XCTAssertEqual(records.bestAveragePacePer100Seconds ?? 0, 72, accuracy: 0.01)
        XCTAssertEqual(records.bestAveragePaceSessionID, "sc-1")
    }

    func testDominantPoolTieBreaksToMostRecentAndKeepsYardsSeparate() {
        let older25m = session(id: "m25", daysAgo: 10, pool: 25, laps: laps(count: 4, meters: 25, seconds: 20, strokes: 12))
        let newer25yd = session(id: "y25", daysAgo: 1, pool: 22.86, laps: laps(count: 4, meters: 22.86, seconds: 19, strokes: 11))

        XCTAssertNotEqual(
            SwimAnalyticsEngine.poolLengthBucket(25),
            SwimAnalyticsEngine.poolLengthBucket(22.86)
        )
        let dominant = SwimAnalyticsEngine.dominantPoolLengthMeters(sessions: [older25m, newer25yd])
        XCTAssertEqual(dominant ?? 0, 22.86, accuracy: 0.001)

        let records = SwimAnalyticsEngine.computeRecords(sessions: [older25m, newer25yd], unit: .metric)
        XCTAssertEqual(records.bestSwolfSessionID, "y25")
        XCTAssertEqual(records.bestSwolfOverall, 30)
    }

    func testOpenWaterOnlyHasNoLapRecordsButKeepsAveragePace() {
        let ow = session(id: "ow", daysAgo: 1, pool: 0, openWater: true, laps: laps(count: 2, meters: 500, seconds: 600, strokes: 300))
        let records = SwimAnalyticsEngine.computeRecords(sessions: [ow], unit: .metric)

        XCTAssertNil(records.lapRecordsPoolLengthMeters)
        XCTAssertNil(records.bestSwolfOverall)
        XCTAssertTrue(records.bestSwolfByStroke.isEmpty)
        XCTAssertNil(records.fastestLapSeconds)
        XCTAssertEqual(records.bestAveragePacePer100Seconds ?? 0, 120, accuracy: 0.01)
        XCTAssertEqual(records.longestSwimSessionID, "ow")
    }

    // MARK: - Coach insight baseline

    func testSwolfImprovedInsightIgnoresOtherPoolLengths() {
        let improvedTitle = NSLocalizedString("insight.swolf_improved_title", comment: "")
        // Prior swims were all in a 50 m pool (SWOLF ~60); today's 25 m swim has SWOLF 36
        // only because the pool is shorter — that is not an improvement.
        let prior50 = (1...3).map {
            session(id: "lc-\($0)", daysAgo: Double($0 + 1), pool: 50, laps: laps(count: 4, meters: 50, seconds: 40, strokes: 20))
        }
        let today25 = session(id: "sc-today", daysAgo: 0, pool: 25, laps: laps(count: 8, meters: 25, seconds: 24, strokes: 12))
        let all = [today25] + prior50

        let crossPool = SwimAnalyticsEngine.analyze(session: today25, allSessions: all)
        XCTAssertFalse(crossPool.coachInsights.contains { $0.title == improvedTitle })

        // Same-pool history with a clearly worse baseline still triggers the insight.
        let prior25 = (1...3).map {
            session(id: "sc-\($0)", daysAgo: Double($0 + 1), pool: 25, laps: laps(count: 8, meters: 25, seconds: 28, strokes: 14))
        }
        let samePool = SwimAnalyticsEngine.analyze(session: today25, allSessions: [today25] + prior25)
        XCTAssertTrue(samePool.coachInsights.contains { $0.title == improvedTitle })
    }
}
