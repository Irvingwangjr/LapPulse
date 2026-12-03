import Foundation

/// 6 realistic multi-lap swim workouts for instant Demo Mode (Simulator, new users & App Review 2.1).
enum SampleSwimData {
    static func buildSessions(now: Date = Date()) -> [SwimSession] {
        let cal = Calendar.current

        func daysAgo(_ d: Int, hour: Int = 7) -> Date {
            let base = cal.date(byAdding: .day, value: -d, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: 30, second: 0, of: base) ?? base
        }

        // Session 1: Yesterday — 1,500m 25m Pool Freestyle Negative Split PR (60 laps = 1500m)
        let s1Laps: [SwimLap] = (1...30).map { i in
            let isSecondHalf = i > 15
            let dur = isSecondHalf ? (26.4 - Double(i % 3) * 0.3) : (27.6 + Double(i % 3) * 0.2)
            let strokes = isSecondHalf ? 11 : 12
            return SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: dur,
                strokeCount: strokes,
                strokeStyle: .freestyle,
                averageHeartRate: isSecondHalf ? 156 : 144,
                isRest: false
            )
        } + [
            SwimLap(index: 31, distanceMeters: 0, durationSeconds: 95, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: 118, isRest: true)
        ] + (32...61).map { i in
            let dur = 25.9 + Double(i % 4) * 0.25
            return SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: dur,
                strokeCount: 11,
                strokeStyle: .freestyle,
                averageHeartRate: 162,
                isRest: false
            )
        }

        let s1Start = daysAgo(1, hour: 7)
        let s1 = SwimSession(
            id: "sample-swim-01",
            startDate: s1Start,
            endDate: s1Start.addingTimeInterval(1690),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .sample,
            sourceName: "Apple Watch Ultra 2 (Sample)",
            activeEnergyKcal: 365,
            averageHeartRate: 154,
            maxHeartRate: 171,
            heartRateZoneMinutes: [1: 2.0, 2: 5.5, 3: 11.2, 4: 8.1, 5: 1.4],
            laps: s1Laps,
            notes: NSLocalizedString("sample.note_1", comment: ""),
            hasUserEdits: false,
            rawDistanceMeters: 1500,
            rawDurationSeconds: 1690
        )

        // Session 2: 3 days ago — 1,200m Mixed Technique (Freestyle + Breaststroke + Backstroke)
        var s2Laps: [SwimLap] = []
        for i in 1...48 {
            let style: SwimStrokeStyle = i <= 24 ? .freestyle : (i <= 36 ? .breaststroke : .backstroke)
            let dur: Double = style == .freestyle ? 28.5 : (style == .breaststroke ? 33.2 : 30.8)
            let str: Int = style == .freestyle ? 13 : (style == .breaststroke ? 10 : 12)
            s2Laps.append(SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: dur + Double(i % 3) * 0.3,
                strokeCount: str,
                strokeStyle: style,
                averageHeartRate: 142,
                isRest: false
            ))
            if i == 24 || i == 36 {
                s2Laps.append(SwimLap(
                    index: i * 100,
                    distanceMeters: 0,
                    durationSeconds: 75,
                    strokeCount: nil,
                    strokeStyle: style,
                    averageHeartRate: 114,
                    isRest: true
                ))
            }
        }
        let s2Start = daysAgo(3, hour: 18)
        let s2 = SwimSession(
            id: "sample-swim-02",
            startDate: s2Start,
            endDate: s2Start.addingTimeInterval(1590),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .sample,
            sourceName: "Apple Watch Series 10 (Sample)",
            activeEnergyKcal: 310,
            averageHeartRate: 141,
            maxHeartRate: 158,
            heartRateZoneMinutes: [1: 3.1, 2: 9.0, 3: 10.4, 4: 4.0, 5: 0.0],
            laps: s2Laps,
            notes: NSLocalizedString("sample.note_2", comment: ""),
            hasUserEdits: false,
            rawDistanceMeters: 1200,
            rawDurationSeconds: 1590
        )

        // Session 3: 6 days ago — 2,000m 50m Olympic Pool Endurance (Longest PR!)
        let s3Laps: [SwimLap] = (1...40).map { i in
            let fatigue = i > 30 ? Double(i - 30) * 0.35 : 0
            return SwimLap(
                index: i,
                distanceMeters: 50,
                durationSeconds: 56.8 + fatigue,
                strokeCount: i > 30 ? 27 : 24,
                strokeStyle: .freestyle,
                averageHeartRate: 149 + Double(i / 8),
                isRest: false
            )
        }
        let s3Start = daysAgo(6, hour: 8)
        let s3 = SwimSession(
            id: "sample-swim-03",
            startDate: s3Start,
            endDate: s3Start.addingTimeInterval(2520),
            isOpenWater: false,
            poolLengthMeters: 50,
            source: .sample,
            sourceName: "Garmin Forerunner (Apple Health)",
            activeEnergyKcal: 515,
            averageHeartRate: 151,
            maxHeartRate: 168,
            heartRateZoneMinutes: [1: 1.5, 2: 8.2, 3: 18.5, 4: 11.8, 5: 2.0],
            laps: s3Laps,
            notes: NSLocalizedString("sample.note_3", comment: ""),
            hasUserEdits: false,
            rawDistanceMeters: 2000,
            rawDurationSeconds: 2520
        )

        // Session 4: 9 days ago — 1,000m Fast Threshold 10×100m
        var s4Laps: [SwimLap] = []
        for i in 1...40 {
            s4Laps.append(SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: 28.2 + Double(i % 4) * 0.2,
                strokeCount: 13,
                strokeStyle: .freestyle,
                averageHeartRate: 164,
                isRest: false
            ))
            if i % 4 == 0 && i < 40 {
                s4Laps.append(SwimLap(
                    index: 100 + i,
                    distanceMeters: 0,
                    durationSeconds: 25,
                    strokeCount: nil,
                    strokeStyle: .freestyle,
                    averageHeartRate: 132,
                    isRest: true
                ))
            }
        }
        let s4Start = daysAgo(9, hour: 19)
        let s4 = SwimSession(
            id: "sample-swim-04",
            startDate: s4Start,
            endDate: s4Start.addingTimeInterval(1380),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .sample,
            sourceName: "Apple Watch Ultra 2 (Sample)",
            activeEnergyKcal: 295,
            averageHeartRate: 158,
            maxHeartRate: 176,
            heartRateZoneMinutes: [1: 1.0, 2: 3.0, 3: 7.5, 4: 9.0, 5: 2.5],
            laps: s4Laps,
            notes: "10×100m CSS pace repeats on 25s rest.",
            hasUserEdits: false,
            rawDistanceMeters: 1000,
            rawDurationSeconds: 1380
        )

        // Session 5: 13 days ago — 1,100m Easy Recovery Breaststroke & Freestyle
        let s5Laps: [SwimLap] = (1...44).map { i in
            SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: 30.6 + Double(i % 3) * 0.4,
                strokeCount: 14,
                strokeStyle: i <= 20 ? .breaststroke : .freestyle,
                averageHeartRate: 134,
                isRest: false
            )
        }
        let s5Start = daysAgo(13, hour: 7)
        let s5 = SwimSession(
            id: "sample-swim-05",
            startDate: s5Start,
            endDate: s5Start.addingTimeInterval(1520),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .sample,
            sourceName: "Apple Watch Series 10 (Sample)",
            activeEnergyKcal: 260,
            averageHeartRate: 134,
            maxHeartRate: 147,
            heartRateZoneMinutes: [1: 4.5, 2: 14.2, 3: 6.1, 4: 0.5, 5: 0.0],
            laps: s5Laps,
            notes: "Zone 2 recovery flush swim.",
            hasUserEdits: false,
            rawDistanceMeters: 1100,
            rawDurationSeconds: 1520
        )

        // Session 6: 18 days ago — 1,500m Open Water Swim
        let s6Start = daysAgo(18, hour: 9)
        let s6 = SwimSession(
            id: "sample-swim-06",
            startDate: s6Start,
            endDate: s6Start.addingTimeInterval(1920),
            isOpenWater: true,
            poolLengthMeters: 0,
            source: .sample,
            sourceName: "Apple Watch Ultra 2 (Sample)",
            activeEnergyKcal: 420,
            averageHeartRate: 148,
            maxHeartRate: 163,
            heartRateZoneMinutes: [1: 2.0, 2: 8.5, 3: 15.0, 4: 6.5, 5: 0.0],
            laps: [
                SwimLap(index: 1, distanceMeters: 500, durationSeconds: 630, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: 145),
                SwimLap(index: 2, distanceMeters: 500, durationSeconds: 645, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: 149),
                SwimLap(index: 3, distanceMeters: 500, durationSeconds: 645, strokeCount: nil, strokeStyle: .freestyle, averageHeartRate: 151)
            ],
            notes: "Open water bay loop — calm tide.",
            hasUserEdits: false,
            rawDistanceMeters: 1500,
            rawDurationSeconds: 1920
        )

        return [s1, s2, s3, s4, s5, s6]
    }

    #if DEBUG
    /// Clean, realistic simulator datasets for marketing screen recordings (`-LapPulseMarketingScenario <name>`).
    /// Marked `.appleWatch` with real watch source names so Demo Mode banners and "(Sample)" labels never appear on camera.
    static func marketingScenarioSessions(named name: String, now: Date = Date()) -> [SwimSession] {
        switch name {
        case "lapfix_1950":
            return buildLapFix1950Scenario(now: now)
        default:
            return []
        }
    }

    private static func buildLapFix1950Scenario(now: Date) -> [SwimSession] {
        let cal = Calendar.current
        func daysAgo(_ d: Int, hour: Int = 7, minute: Int = 15) -> Date {
            let base = cal.date(byAdding: .day, value: -d, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        }

        // Today: 25m pool, 78 active freestyle lengths = 1,950 m (missing 2 lengths from a 2,000 m set)
        var laps: [SwimLap] = []
        laps.reserveCapacity(79)
        for i in 1...40 {
            let dur = 26.2 + Double(i % 4) * 0.25
            let strokes = (i % 3 == 0) ? 12 : 11
            laps.append(SwimLap(
                index: i,
                distanceMeters: 25,
                durationSeconds: dur,
                strokeCount: strokes,
                strokeStyle: .freestyle,
                averageHeartRate: 146 + Double(i / 5),
                isRest: false
            ))
        }
        laps.append(SwimLap(
            index: 41,
            distanceMeters: 0,
            durationSeconds: 75,
            strokeCount: nil,
            strokeStyle: .freestyle,
            averageHeartRate: 118,
            isRest: true
        ))
        for j in 1...38 {
            let idx = 41 + j
            let dur = 26.0 + Double(j % 3) * 0.3
            let strokes = (j % 4 == 0) ? 12 : 11
            laps.append(SwimLap(
                index: idx,
                distanceMeters: 25,
                durationSeconds: dur,
                strokeCount: strokes,
                strokeStyle: .freestyle,
                averageHeartRate: 154 + Double(j / 6),
                isRest: false
            ))
        }

        let todayStart = daysAgo(0, hour: 7, minute: 15)
        let todayDuration = laps.reduce(0.0) { $0 + $1.durationSeconds }
        let todaySwim = SwimSession(
            id: "mkt-lapfix-1950-today",
            startDate: todayStart,
            endDate: todayStart.addingTimeInterval(todayDuration),
            isOpenWater: false,
            poolLengthMeters: 25,
            source: .appleWatch,
            sourceName: "Apple Watch Ultra 2",
            activeEnergyKcal: 468,
            averageHeartRate: 152,
            maxHeartRate: 168,
            heartRateZoneMinutes: [1: 2.0, 2: 6.5, 3: 15.5, 4: 10.2, 5: 1.4],
            laps: laps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: 1950,
            rawDurationSeconds: todayDuration
        )

        // Prior sessions this week & month so Pool Hub weekly/monthly totals & habit grid look realistic
        let priorSwims: [SwimSession] = buildSessions(now: now).dropFirst().prefix(4).enumerated().map { idx, s in
            SwimSession(
                id: "mkt-lapfix-prior-\(idx + 1)",
                startDate: daysAgo(idx + 2, hour: 7, minute: 30),
                endDate: daysAgo(idx + 2, hour: 7, minute: 30).addingTimeInterval(s.rawDurationSeconds),
                isOpenWater: s.isOpenWater,
                poolLengthMeters: s.poolLengthMeters,
                source: .appleWatch,
                sourceName: "Apple Watch Ultra 2",
                activeEnergyKcal: s.activeEnergyKcal,
                averageHeartRate: s.averageHeartRate,
                maxHeartRate: s.maxHeartRate,
                heartRateZoneMinutes: s.heartRateZoneMinutes,
                laps: s.laps,
                notes: "",
                hasUserEdits: false,
                rawDistanceMeters: s.rawDistanceMeters,
                rawDurationSeconds: s.rawDurationSeconds
            )
        }

        return [todaySwim] + priorSwims
    }
    #endif
}
