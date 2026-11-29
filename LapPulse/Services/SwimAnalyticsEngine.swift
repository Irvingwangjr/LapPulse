import Foundation

struct StrokeBreakdownItem: Identifiable, Hashable {
    var id: SwimStrokeStyle { style }
    let style: SwimStrokeStyle
    let distanceMeters: Double
    let durationSeconds: Double
    let lapCount: Int
    let averageSwolf: Double?
    let averageDPSMeters: Double?

    func pacePer100(unit: SwimUnitSystem) -> Double? {
        let u = unit.convertMeters(distanceMeters)
        guard u > 1, durationSeconds > 1 else { return nil }
        return durationSeconds / (u / 100.0)
    }
}

struct CoachInsight: Identifiable, Hashable {
    let id = UUID()
    let icon: String
    let accentHex: String
    let title: String
    let detail: String
}

struct SwimSessionMetrics {
    let activeLaps: [SwimLap]
    let totalDistanceMeters: Double
    let activeDurationSeconds: Double
    let restDurationSeconds: Double
    let totalElapsedSeconds: Double
    let poolLengthMeters: Double
    let averageSwolf: Double?
    let bestLapSwolf: Int?
    let averageDPSMeters: Double?
    let averageSPM: Double?
    let primaryStroke: SwimStrokeStyle
    let strokeBreakdown: [StrokeBreakdownItem]
    let coachInsights: [CoachInsight]

    func activePacePer100(unit: SwimUnitSystem) -> Double? {
        let u = unit.convertMeters(totalDistanceMeters)
        guard u > 1, activeDurationSeconds > 1 else { return nil }
        return activeDurationSeconds / (u / 100.0)
    }
    var swolfGradeLocalized: String? {
        guard let s = averageSwolf else { return nil }
        let norm25 = poolLengthMeters >= 45 ? s * 0.52 : s
        if norm25 < 32 { return NSLocalizedString("swolf.grade_elite", comment: "") }
        if norm25 < 40 { return NSLocalizedString("swolf.grade_smooth", comment: "") }
        if norm25 < 48 { return NSLocalizedString("swolf.grade_steady", comment: "") }
        return NSLocalizedString("swolf.grade_building", comment: "")
    }
}

struct SwimPersonalRecords {
    /// Best whole-session average active pace per 100 (sessions >= 100 m). Not a true
    /// fastest-100 split, so it is labelled "Best Avg Pace" in the UI.
    let bestAveragePacePer100Seconds: Double?
    let bestAveragePaceSessionID: String?
    let bestAveragePaceDate: Date?

    /// Pool length (meters) that the lap-level records below were computed for:
    /// the swimmer's most common pool. `nil` when there are no pool swims.
    let lapRecordsPoolLengthMeters: Double?

    let fastestLapSeconds: Double?
    let fastestLapMeters: Double?
    let fastestLapSessionID: String?

    let bestSwolfOverall: Int?
    let bestSwolfStroke: SwimStrokeStyle?
    let bestSwolfSessionID: String?
    let bestSwolfPoolLengthMeters: Double?
    let bestSwolfByStroke: [SwimStrokeStyle: Int]

    let longestSwimMeters: Double?
    let longestSwimSessionID: String?
    let longestSwimDate: Date?

    let weeklyDistanceMeters: Double
    let monthlyDistanceMeters: Double
    let yearlyDistanceMeters: Double
    let currentWeekStreak: Int
    let prSessionIDs: Set<String>

    static let empty = SwimPersonalRecords(
        bestAveragePacePer100Seconds: nil,
        bestAveragePaceSessionID: nil,
        bestAveragePaceDate: nil,
        lapRecordsPoolLengthMeters: nil,
        fastestLapSeconds: nil,
        fastestLapMeters: nil,
        fastestLapSessionID: nil,
        bestSwolfOverall: nil,
        bestSwolfStroke: nil,
        bestSwolfSessionID: nil,
        bestSwolfPoolLengthMeters: nil,
        bestSwolfByStroke: [:],
        longestSwimMeters: nil,
        longestSwimSessionID: nil,
        longestSwimDate: nil,
        weeklyDistanceMeters: 0,
        monthlyDistanceMeters: 0,
        yearlyDistanceMeters: 0,
        currentWeekStreak: 0,
        prSessionIDs: []
    )

    /// English Channel crossing distance = 33.8 km (33,800 m)
    var englishChannelPercent: Double {
        min(999.0, (yearlyDistanceMeters / 33_800.0) * 100.0)
    }

    var olympicPoolLengthsYearly: Int {
        Int((yearlyDistanceMeters / 50.0).rounded())
    }
}

struct CSSResult {
    let cssPacePer100Seconds: Double
    let easyMinPace: Double
    let easyMaxPace: Double
    let thresholdMinPace: Double
    let thresholdMaxPace: Double
    let sprintMaxPace: Double
}

enum SwimAnalyticsEngine {
    static func analyze(session: SwimSession, allSessions: [SwimSession] = []) -> SwimSessionMetrics {
        let activeLaps = session.laps.filter { !$0.isRest && $0.distanceMeters > 0 }
        let restLaps = session.laps.filter { $0.isRest }

        let totalDist: Double
        let activeDur: Double
        let restDur: Double

        if !activeLaps.isEmpty {
            totalDist = activeLaps.reduce(0) { $0 + $1.distanceMeters }
            activeDur = activeLaps.reduce(0) { $0 + $1.durationSeconds }
            let explicitRest = restLaps.reduce(0) { $0 + $1.durationSeconds }
            let inferredRest = max(0, session.rawDurationSeconds - activeDur)
            restDur = explicitRest > 0 ? explicitRest : inferredRest
        } else {
            totalDist = session.rawDistanceMeters
            activeDur = session.rawDurationSeconds
            restDur = 0
        }

        let totalElapsed = max(activeDur + restDur, session.rawDurationSeconds)

        let swolfs = activeLaps.compactMap(\.swolf)
        let avgSwolf = swolfs.isEmpty ? nil : Double(swolfs.reduce(0, +)) / Double(swolfs.count)
        let bestSwolf = swolfs.min()

        let dpsList = activeLaps.compactMap(\.dpsMeters)
        let avgDPS = dpsList.isEmpty ? nil : dpsList.reduce(0, +) / Double(dpsList.count)

        let strokeLaps = activeLaps.filter { ($0.strokeCount ?? 0) > 0 && $0.durationSeconds > 1 }
        let totalStrokes = strokeLaps.reduce(0) { $0 + ($1.strokeCount ?? 0) }
        let totalStrokeTime = strokeLaps.reduce(0.0) { $0 + $1.durationSeconds }
        let avgSPM = totalStrokeTime > 10 ? (Double(totalStrokes) / (totalStrokeTime / 60.0)) : nil

        let firstLapOrder: [SwimStrokeStyle: Int] = {
            var map: [SwimStrokeStyle: Int] = [:]
            for (idx, lap) in activeLaps.enumerated() where map[lap.strokeStyle] == nil {
                map[lap.strokeStyle] = idx
            }
            return map
        }()
        let grouped = Dictionary(grouping: activeLaps, by: \.strokeStyle)
        let breakdown: [StrokeBreakdownItem] = grouped.map { style, list in
            let d = list.reduce(0) { $0 + $1.distanceMeters }
            let t = list.reduce(0) { $0 + $1.durationSeconds }
            let sVals = list.compactMap(\.swolf)
            let dVals = list.compactMap(\.dpsMeters)
            return StrokeBreakdownItem(
                style: style,
                distanceMeters: d,
                durationSeconds: t,
                lapCount: list.count,
                averageSwolf: sVals.isEmpty ? nil : Double(sVals.reduce(0, +)) / Double(sVals.count),
                averageDPSMeters: dVals.isEmpty ? nil : dVals.reduce(0, +) / Double(dVals.count)
            )
        }
        .sorted { lhs, rhs in
            if abs(lhs.distanceMeters - rhs.distanceMeters) > 0.01 {
                return lhs.distanceMeters > rhs.distanceMeters
            }
            let lhsOrder = firstLapOrder[lhs.style] ?? Int.max
            let rhsOrder = firstLapOrder[rhs.style] ?? Int.max
            if lhsOrder != rhsOrder {
                return lhsOrder < rhsOrder
            }
            return lhs.style.rawValue < rhs.style.rawValue
        }

        let primaryStroke = breakdown.first?.style ?? .freestyle

        let insights = buildCoachInsights(
            session: session,
            activeLaps: activeLaps,
            avgSwolf: avgSwolf,
            restDur: restDur,
            activeDur: activeDur,
            allSessions: allSessions
        )

        return SwimSessionMetrics(
            activeLaps: activeLaps,
            totalDistanceMeters: totalDist,
            activeDurationSeconds: activeDur,
            restDurationSeconds: restDur,
            totalElapsedSeconds: totalElapsed,
            poolLengthMeters: session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0,
            averageSwolf: avgSwolf,
            bestLapSwolf: bestSwolf,
            averageDPSMeters: avgDPS,
            averageSPM: avgSPM,
            primaryStroke: primaryStroke,
            strokeBreakdown: breakdown,
            coachInsights: insights
        )
    }

    private static func buildCoachInsights(
        session: SwimSession,
        activeLaps: [SwimLap],
        avgSwolf: Double?,
        restDur: Double,
        activeDur: Double,
        allSessions: [SwimSession]
    ) -> [CoachInsight] {
        var list: [CoachInsight] = []

        // 1. Pacing split analysis (first half vs second half — ONLY when both halves use the same dominant stroke!)
        if activeLaps.count >= 6 {
            let half = activeLaps.count / 2
            let first = Array(activeLaps.prefix(half))
            let second = Array(activeLaps.suffix(activeLaps.count - half))
            let firstStrokes = Set(first.map(\.strokeStyle))
            let secondStrokes = Set(second.map(\.strokeStyle))
            let sameStrokeComparison = firstStrokes.count == 1 && firstStrokes == secondStrokes

            if sameStrokeComparison {
                let firstPace = first.reduce(0) { $0 + $1.durationSeconds } / max(1, first.reduce(0) { $0 + $1.distanceMeters })
                let secondPace = second.reduce(0) { $0 + $1.durationSeconds } / max(1, second.reduce(0) { $0 + $1.distanceMeters })
                let deltaPct = ((secondPace - firstPace) / max(0.01, firstPace)) * 100.0

                if deltaPct <= -1.0 {
                    list.append(CoachInsight(
                        icon: "bolt.fill",
                        accentHex: "#10B981",
                        title: NSLocalizedString("insight.negative_split_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.negative_split_body", comment: ""), abs(deltaPct))
                    ))
                } else if deltaPct <= 3.5 {
                    list.append(CoachInsight(
                        icon: "metronome.fill",
                        accentHex: "#06B6D4",
                        title: NSLocalizedString("insight.even_pace_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.even_pace_body", comment: ""), abs(deltaPct))
                    ))
                } else {
                    list.append(CoachInsight(
                        icon: "waveform.path.ecg",
                        accentHex: "#F59E0B",
                        title: NSLocalizedString("insight.fade_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.fade_body", comment: ""), deltaPct)
                    ))
                }
            }
        }

        // 2. Late-session SWOLF drift check
        if activeLaps.count >= 8 {
            let swolfs = activeLaps.compactMap(\.swolf)
            if swolfs.count >= 8 {
                let q = max(2, swolfs.count / 4)
                let early = Double(swolfs.prefix(q).reduce(0, +)) / Double(q)
                let late = Double(swolfs.suffix(q).reduce(0, +)) / Double(q)
                let diff = late - early
                if diff >= 3.0 {
                    list.append(CoachInsight(
                        icon: "figure.pool.swim",
                        accentHex: "#F97316",
                        title: NSLocalizedString("insight.swolf_drift_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.swolf_drift_body", comment: ""), diff)
                    ))
                } else if diff <= -1.5 {
                    list.append(CoachInsight(
                        icon: "sparkles",
                        accentHex: "#10B981",
                        title: NSLocalizedString("insight.swolf_warm_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.swolf_warm_body", comment: ""), abs(diff))
                    ))
                }
            }
        }

        // 3. Compare SWOLF vs recent baseline
        if let avgSwolf, allSessions.count >= 2, !session.isOpenWater {
            let priorSwolfs = allSessions
                .filter {
                    $0.id != session.id && $0.startDate < session.startDate && !$0.isOpenWater
                        // SWOLF is only comparable within one pool length (a 50 m length roughly doubles it).
                        && poolLengthBucket($0.poolLengthMeters) == poolLengthBucket(session.poolLengthMeters)
                }
                .prefix(6)
                .compactMap { analyzeLiteSwolf($0) }
            if !priorSwolfs.isEmpty {
                let baseline = priorSwolfs.reduce(0, +) / Double(priorSwolfs.count)
                let improved = baseline - avgSwolf
                if improved >= 1.5 {
                    list.append(CoachInsight(
                        icon: "trophy.fill",
                        accentHex: "#0284C7",
                        title: NSLocalizedString("insight.swolf_improved_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.swolf_improved_body", comment: ""), baseline, avgSwolf)
                    ))
                }
            }
        }

        // 4. Rest ratio summary if intervals detected
        if restDur >= 30, activeDur > 60 {
            let workPct = (activeDur / (activeDur + restDur)) * 100.0
            list.append(CoachInsight(
                icon: "timer",
                accentHex: "#6366F1",
                title: NSLocalizedString("insight.rest_ratio_title", comment: ""),
                detail: String(format: NSLocalizedString("insight.rest_ratio_body", comment: ""), workPct, SwimFormatters.formatDuration(restDur))
            ))
        }

        if list.isEmpty {
            list.append(CoachInsight(
                icon: "checkmark.seal.fill",
                accentHex: "#06B6D4",
                title: NSLocalizedString("insight.solid_session_title", comment: ""),
                detail: NSLocalizedString("insight.solid_session_body", comment: "")
            ))
        }
        return Array(list.prefix(3))
    }

    private static func analyzeLiteSwolf(_ session: SwimSession) -> Double? {
        let vals = session.laps.compactMap(\.swolf)
        guard !vals.isEmpty else { return nil }
        return Double(vals.reduce(0, +)) / Double(vals.count)
    }

    /// Buckets pool lengths at 0.1 m so 25 yd (22.86 m) never merges with 25 m.
    static func poolLengthBucket(_ meters: Double) -> Int {
        Int((meters * 10).rounded())
    }

    /// The pool length the swimmer uses most (by number of pool sessions);
    /// ties go to the pool of the most recent session. Open water is ignored.
    static func dominantPoolLengthMeters(sessions: [SwimSession]) -> Double? {
        var stats: [Int: (count: Int, latest: Date, meters: Double)] = [:]
        for s in sessions where !s.isOpenWater && s.poolLengthMeters > 0 {
            let key = poolLengthBucket(s.poolLengthMeters)
            if var cur = stats[key] {
                cur.count += 1
                if s.startDate > cur.latest {
                    cur.latest = s.startDate
                    cur.meters = s.poolLengthMeters
                }
                stats[key] = cur
            } else {
                stats[key] = (1, s.startDate, s.poolLengthMeters)
            }
        }
        let best = stats.values.max { a, b in
            a.count != b.count ? a.count < b.count : a.latest < b.latest
        }
        return best?.meters
    }

    static func computeRecords(
        sessions: [SwimSession],
        unit: SwimUnitSystem,
        now: Date = Date()
    ) -> SwimPersonalRecords {
        var bestAvgPace: Double?
        var bestAvgPaceID: String?
        var bestAvgPaceDate: Date?

        // Lap-level PRs are only comparable within one pool length (a 25 m lap always
        // "beats" a 50 m lap), so they are scoped to the swimmer's most common pool.
        let recordsPoolMeters = dominantPoolLengthMeters(sessions: sessions)
        let recordsPoolBucket = recordsPoolMeters.map(poolLengthBucket)

        var fastestLap: Double?
        var fastestLapMeters: Double?
        var fastestLapID: String?

        var bestSwolf: Int?
        var bestSwolfStroke: SwimStrokeStyle?
        var bestSwolfID: String?
        var bestSwolfPoolLen: Double?
        var bestByStroke: [SwimStrokeStyle: Int] = [:]

        var longestDist: Double?
        var longestID: String?
        var longestDate: Date?

        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday-start ISO week, aligned with HabitKit grid & Apple Fitness
        let weekStart = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let yearStart = cal.date(from: cal.dateComponents([.year], from: now)) ?? now

        var weekDist = 0.0
        var monthDist = 0.0
        var yearDist = 0.0
        var activeWeeks: Set<String> = []

        for s in sessions {
            let m = analyze(session: s)
            if s.startDate >= weekStart { weekDist += m.totalDistanceMeters }
            if s.startDate >= monthStart { monthDist += m.totalDistanceMeters }
            if s.startDate >= yearStart { yearDist += m.totalDistanceMeters }

            let wk = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: s.startDate)
            if let y = wk.yearForWeekOfYear, let w = wk.weekOfYear {
                activeWeeks.insert("\(y)-\(w)")
            }

            if m.totalDistanceMeters >= 100, let pace = m.activePacePer100(unit: unit) {
                if bestAvgPace == nil || pace < bestAvgPace! {
                    bestAvgPace = pace
                    bestAvgPaceID = s.id
                    bestAvgPaceDate = s.startDate
                }
            }

            if m.totalDistanceMeters > (longestDist ?? 0) {
                longestDist = m.totalDistanceMeters
                longestID = s.id
                longestDate = s.startDate
            }

            let isRecordsPool = !s.isOpenWater
                && recordsPoolBucket != nil
                && poolLengthBucket(s.poolLengthMeters) == recordsPoolBucket
            for lap in m.activeLaps where isRecordsPool {
                if lap.distanceMeters >= 20, lap.durationSeconds >= 8 {
                    if fastestLap == nil || lap.durationSeconds < fastestLap! {
                        fastestLap = lap.durationSeconds
                        fastestLapMeters = lap.distanceMeters
                        fastestLapID = s.id
                    }
                }
                if let sw = lap.swolf, sw >= 15 {
                    if bestSwolf == nil || sw < bestSwolf! {
                        bestSwolf = sw
                        bestSwolfStroke = lap.strokeStyle
                        bestSwolfID = s.id
                        bestSwolfPoolLen = s.poolLengthMeters > 0 ? s.poolLengthMeters : 25.0
                    }
                    if let cur = bestByStroke[lap.strokeStyle] {
                        if sw < cur { bestByStroke[lap.strokeStyle] = sw }
                    } else {
                        bestByStroke[lap.strokeStyle] = sw
                    }
                }
            }
        }

        // Weekly streak calculation
        var streak = 0
        let probeDate = weekStart
        for offset in 0..<52 {
            let d = cal.date(byAdding: .weekOfYear, value: -offset, to: probeDate) ?? probeDate
            let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: d)
            let key = "\(c.yearForWeekOfYear ?? 0)-\(c.weekOfYear ?? 0)"
            if activeWeeks.contains(key) {
                streak += 1
            } else if offset == 0 {
                // Allow current week still in progress
                continue
            } else {
                break
            }
        }

        var prIDs: Set<String> = []
        if let id = bestAvgPaceID { prIDs.insert(id) }
        if let id = fastestLapID { prIDs.insert(id) }
        if let id = bestSwolfID { prIDs.insert(id) }
        if let id = longestID { prIDs.insert(id) }

        return SwimPersonalRecords(
            bestAveragePacePer100Seconds: bestAvgPace,
            bestAveragePaceSessionID: bestAvgPaceID,
            bestAveragePaceDate: bestAvgPaceDate,
            lapRecordsPoolLengthMeters: recordsPoolMeters,
            fastestLapSeconds: fastestLap,
            fastestLapMeters: fastestLapMeters,
            fastestLapSessionID: fastestLapID,
            bestSwolfOverall: bestSwolf,
            bestSwolfStroke: bestSwolfStroke,
            bestSwolfSessionID: bestSwolfID,
            bestSwolfPoolLengthMeters: bestSwolfPoolLen,
            bestSwolfByStroke: bestByStroke,
            longestSwimMeters: longestDist,
            longestSwimSessionID: longestID,
            longestSwimDate: longestDate,
            weeklyDistanceMeters: weekDist,
            monthlyDistanceMeters: monthDist,
            yearlyDistanceMeters: yearDist,
            currentWeekStreak: streak,
            prSessionIDs: prIDs
        )
    }

    static func computeCSS(time400Seconds: Double, time200Seconds: Double) -> CSSResult? {
        let diff = time400Seconds - time200Seconds
        guard time400Seconds > 120, time200Seconds > 60, diff > 25 else { return nil }
        // Standard Critical Swim Speed formula: speed = (400 - 200) / (T400 - T200) m/s -> sec per 100m = diff / 2
        let cssPer100 = diff / 2.0
        return CSSResult(
            cssPacePer100Seconds: cssPer100,
            easyMinPace: cssPer100 + 8,
            easyMaxPace: cssPer100 + 16,
            thresholdMinPace: max(45, cssPer100 - 2),
            thresholdMaxPace: cssPer100 + 2,
            sprintMaxPace: max(40, cssPer100 - 6)
        )
    }
}

enum SwimFormatters {
    static func formatPace(_ secondsPer100: Double?) -> String {
        guard let sec = secondsPer100, sec.isFinite, sec > 10, sec < 1200 else {
            return "--:--"
        }
        let total = Int(sec.rounded())
        let m = total / 60
        let s = total % 60
        return String(format: "%d'%02d\"", m, s)
    }

    static func formatDuration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%dh %02dm", h, m)
        }
        if m > 0 {
            return String(format: "%dm %02ds", m, s)
        }
        return "\(s)s"
    }

    static func formatLapTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "--" }
        if seconds >= 60 {
            let m = Int(seconds) / 60
            let s = seconds - Double(m * 60)
            return String(format: "%d:%04.1f", m, s)
        }
        return String(format: "%.1fs", seconds)
    }

    /// Compact localized date (omits current year to avoid navigation title & row truncation like "2026年1...").
    static func formatCompactDate(_ date: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let sameYear = cal.component(.year, from: date) == cal.component(.year, from: now)
        if sameYear {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        return date.formatted(.dateTime.year(.twoDigits).month(.abbreviated).day())
    }
}
