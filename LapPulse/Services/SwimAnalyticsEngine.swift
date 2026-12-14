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

struct NextSwimFocus: Hashable {
    let title: String
    let mainSet: String
    let targetCue: String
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
    let nextSwimFocus: NextSwimFocus?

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
    /// Physically plausible single-lap SWOLF bounds by pool length.
    /// Filters out Watch sensor glitches (e.g. SWOLF 15) and unpaused poolside rests (e.g. SWOLF 484).
    static func validSwolfRange(poolLengthMeters: Double) -> ClosedRange<Int> {
        let len = poolLengthMeters > 0 ? poolLengthMeters : 25.0
        return len >= 45.0 ? 45...240 : 22...160
    }

    static func validSwolf(for lap: SwimLap, poolLengthMeters: Double) -> Int? {
        guard let sw = lap.swolf else { return nil }
        return validSwolfRange(poolLengthMeters: poolLengthMeters).contains(sw) ? sw : nil
    }

    static func analyze(
        session: SwimSession,
        allSessions: [SwimSession] = [],
        unit: SwimUnitSystem = .metric
    ) -> SwimSessionMetrics {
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

        let resolvedPoolLen = session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0
        let swolfs = activeLaps.compactMap { validSwolf(for: $0, poolLengthMeters: resolvedPoolLen) }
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
            let sVals = list.compactMap { validSwolf(for: $0, poolLengthMeters: resolvedPoolLen) }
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

        let activeUnits = unit.convertMeters(totalDist)
        let activePace100: Double? = (activeUnits > 1 && activeDur > 1) ? (activeDur / (activeUnits / 100.0)) : nil

        let diag = buildCoachInsights(
            session: session,
            activeLaps: activeLaps,
            restLaps: restLaps,
            primaryStroke: primaryStroke,
            avgSwolf: avgSwolf,
            restDur: restDur,
            activeDur: activeDur,
            totalDist: totalDist,
            allSessions: allSessions,
            unit: unit
        )

        let nextFocus = buildNextSwimFocus(
            session: session,
            activeLaps: activeLaps,
            totalDist: totalDist,
            primaryStroke: primaryStroke,
            avgPacePer100: activePace100,
            hasStrokeBreakdown: diag.hasStrokeBreakdown,
            hasAerobicFade: diag.hasAerobicFade,
            unit: unit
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
            coachInsights: diag.insights,
            nextSwimFocus: nextFocus
        )
    }

    private struct DiagnosticResult {
        let insights: [CoachInsight]
        let hasStrokeBreakdown: Bool
        let hasAerobicFade: Bool
    }

    private static func buildCoachInsights(
        session: SwimSession,
        activeLaps: [SwimLap],
        restLaps: [SwimLap],
        primaryStroke: SwimStrokeStyle,
        avgSwolf: Double?,
        restDur: Double,
        activeDur: Double,
        totalDist: Double,
        allSessions: [SwimSession],
        unit: SwimUnitSystem
    ) -> DiagnosticResult {
        var list: [CoachInsight] = []
        var hasStrokeBreakdown = false
        var hasAerobicFade = false

        let allSameStroke = Set(activeLaps.map(\.strokeStyle)).count == 1

        // 1. Pacing split + Stroke vs. Cadence Attribution (ONLY when both halves share the same single stroke!)
        if activeLaps.count >= 6 {
            let half = activeLaps.count / 2
            let first = Array(activeLaps.prefix(half))
            let second = Array(activeLaps.suffix(activeLaps.count - half))
            let firstStrokesSet = Set(first.map(\.strokeStyle))
            let secondStrokesSet = Set(second.map(\.strokeStyle))
            let sameStrokeComparison = firstStrokesSet.count == 1 && firstStrokesSet == secondStrokesSet

            if sameStrokeComparison {
                let firstPace = first.reduce(0) { $0 + $1.durationSeconds } / max(1, first.reduce(0) { $0 + $1.distanceMeters })
                let secondPace = second.reduce(0) { $0 + $1.durationSeconds } / max(1, second.reduce(0) { $0 + $1.distanceMeters })
                let deltaPct = ((secondPace - firstPace) / max(0.01, firstPace)) * 100.0

                let firstSC = first.compactMap(\.strokeCount).filter { $0 > 0 }
                let secondSC = second.compactMap(\.strokeCount).filter { $0 > 0 }
                let hasStrokeCounts = firstSC.count >= max(2, first.count / 2) && secondSC.count >= max(2, second.count / 2)
                let strokeDelta: Double? = hasStrokeCounts
                    ? (Double(secondSC.reduce(0, +)) / Double(secondSC.count)) - (Double(firstSC.reduce(0, +)) / Double(firstSC.count))
                    : nil

                let spmDelta: Double? = {
                    guard hasStrokeCounts else { return nil }
                    let fLaps = first.filter { ($0.strokeCount ?? 0) > 0 && $0.durationSeconds > 1 }
                    let sLaps = second.filter { ($0.strokeCount ?? 0) > 0 && $0.durationSeconds > 1 }
                    let fTime = fLaps.reduce(0.0) { $0 + $1.durationSeconds }
                    let sTime = sLaps.reduce(0.0) { $0 + $1.durationSeconds }
                    guard fTime > 10, sTime > 10 else { return nil }
                    let fSPM = Double(fLaps.reduce(0) { $0 + ($1.strokeCount ?? 0) }) / (fTime / 60.0)
                    let sSPM = Double(sLaps.reduce(0) { $0 + ($1.strokeCount ?? 0) }) / (sTime / 60.0)
                    return sSPM - fSPM
                }()

                if deltaPct > 3.5, let sDelta = strokeDelta, sDelta >= 1.0 {
                    hasStrokeBreakdown = true
                    list.append(CoachInsight(
                        icon: "figure.pool.swim",
                        accentHex: "#F97316",
                        title: NSLocalizedString("insight.catch_breakdown_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.catch_breakdown_body", comment: ""), deltaPct, sDelta)
                    ))
                } else if deltaPct > 3.5, let cDelta = spmDelta, cDelta <= -1.5 {
                    hasAerobicFade = true
                    list.append(CoachInsight(
                        icon: "lungs.fill",
                        accentHex: "#F59E0B",
                        title: NSLocalizedString("insight.cadence_fade_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.cadence_fade_body", comment: ""), deltaPct, abs(cDelta))
                    ))
                } else if deltaPct <= -1.0, let sDelta = strokeDelta, sDelta <= 0.2 {
                    list.append(CoachInsight(
                        icon: "bolt.fill",
                        accentHex: "#10B981",
                        title: NSLocalizedString("insight.efficient_neg_split_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.efficient_neg_split_body", comment: ""), abs(deltaPct))
                    ))
                } else if deltaPct <= -1.0 {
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
                    hasAerobicFade = true
                    list.append(CoachInsight(
                        icon: "waveform.path.ecg",
                        accentHex: "#F59E0B",
                        title: NSLocalizedString("insight.fade_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.fade_body", comment: ""), deltaPct)
                    ))
                }
            }
        }

        // 2. Fatigue Inflection Point (exact lap & distance where pace drops >= 6% for 2 consecutive laps)
        if activeLaps.count >= 8 && allSameStroke && !session.isOpenWater {
            let cruiseSlice = Array(activeLaps[1...min(3, activeLaps.count - 1)])
            let cruisePace = cruiseSlice.reduce(0.0) { $0 + $1.durationSeconds } / max(1.0, cruiseSlice.reduce(0.0) { $0 + $1.distanceMeters })
            var cumulativeBefore = activeLaps[0...3].reduce(0.0) { $0 + $1.distanceMeters }
            for i in 4..<(activeLaps.count - 1) {
                let p1 = activeLaps[i].durationSeconds / max(1.0, activeLaps[i].distanceMeters)
                let p2 = activeLaps[i + 1].durationSeconds / max(1.0, activeLaps[i + 1].distanceMeters)
                let drop1 = (p1 - cruisePace) / max(0.01, cruisePace)
                let drop2 = (p2 - cruisePace) / max(0.01, cruisePace)
                if drop1 >= 0.06 && drop2 >= 0.06 {
                    hasAerobicFade = true
                    let distStr = unit.formatDistance(cumulativeBefore)
                    let dropPct = ((drop1 + drop2) / 2.0) * 100.0
                    list.append(CoachInsight(
                        icon: "chart.line.downtrend.xyaxis",
                        accentHex: "#F59E0B",
                        title: NSLocalizedString("insight.inflection_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.inflection_body", comment: ""), i + 1, distStr, dropPct)
                    ))
                    break
                }
                cumulativeBefore += activeLaps[i].distanceMeters
            }
        }

        // 3. Cross-session Aerobic Efficiency (same stroke & pool length, comparable pace ±5%, HR delta)
        if let curHR = session.averageHeartRate, curHR > 50, totalDist >= 200, activeDur > 30 {
            let curPaceSecPerM = activeDur / totalDist
            let cutoff = session.startDate.addingTimeInterval(-30 * 86_400)
            let comparableHRs: [Double] = allSessions.compactMap { other in
                guard other.id != session.id,
                      other.startDate < session.startDate,
                      other.startDate >= cutoff,
                      other.isOpenWater == session.isOpenWater,
                      let oHR = other.averageHeartRate, oHR > 50
                else { return nil }
                if !session.isOpenWater && poolLengthBucket(other.poolLengthMeters) != poolLengthBucket(session.poolLengthMeters) {
                    return nil
                }
                let oActive = other.laps.filter { !$0.isRest && $0.distanceMeters > 0 }
                let oDist = oActive.isEmpty ? other.rawDistanceMeters : oActive.reduce(0) { $0 + $1.distanceMeters }
                let oDur = oActive.isEmpty ? other.rawDurationSeconds : oActive.reduce(0) { $0 + $1.durationSeconds }
                guard oDist >= 200, oDur > 30 else { return nil }
                if let dom = dominantStrokeLite(other), dom != primaryStroke { return nil }
                let oPace = oDur / oDist
                let paceDiff = abs(oPace - curPaceSecPerM) / max(0.01, curPaceSecPerM)
                return paceDiff <= 0.05 ? oHR : nil
            }
            if !comparableHRs.isEmpty {
                let baseHR = comparableHRs.reduce(0, +) / Double(comparableHRs.count)
                let hrDelta = curHR - baseHR
                if hrDelta <= -4.0 {
                    list.append(CoachInsight(
                        icon: "heart.fill",
                        accentHex: "#10B981",
                        title: NSLocalizedString("insight.aerobic_gain_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.aerobic_gain_body", comment: ""), abs(hrDelta))
                    ))
                } else if hrDelta >= 6.0 {
                    list.append(CoachInsight(
                        icon: "heart.text.square",
                        accentHex: "#F97316",
                        title: NSLocalizedString("insight.aerobic_fatigue_title", comment: ""),
                        detail: String(format: NSLocalizedString("insight.aerobic_fatigue_body", comment: ""), hrDelta)
                    ))
                }
            }
        }

        // 4. Late-session SWOLF drift check (skip if catch breakdown or cadence fade already attributed it)
        if activeLaps.count >= 8 && !hasStrokeBreakdown && !hasAerobicFade {
            let poolLen = session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0
            let swolfs = activeLaps.compactMap { validSwolf(for: $0, poolLengthMeters: poolLen) }
            if swolfs.count >= 8 {
                let q = max(2, swolfs.count / 4)
                let early = Double(swolfs.prefix(q).reduce(0, +)) / Double(q)
                let late = Double(swolfs.suffix(q).reduce(0, +)) / Double(q)
                let diff = late - early
                if diff >= 3.0 {
                    hasStrokeBreakdown = true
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

        // 5. Compare SWOLF vs recent baseline (same pool length)
        if let avgSwolf, allSessions.count >= 2, !session.isOpenWater {
            let priorSwolfs = allSessions
                .filter {
                    $0.id != session.id && $0.startDate < session.startDate && !$0.isOpenWater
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

        // 6. Structured Interval Set vs. Rest ratio summary
        if restDur >= 30, activeDur > 60 {
            let workPct = (activeDur / (activeDur + restDur)) * 100.0
            let significantRests = restLaps.filter { $0.durationSeconds >= 10 }.count
            if significantRests >= 2 {
                let intervals = significantRests + 1
                list.append(CoachInsight(
                    icon: "timer",
                    accentHex: "#6366F1",
                    title: NSLocalizedString("insight.interval_set_title", comment: ""),
                    detail: String(format: NSLocalizedString("insight.interval_set_body", comment: ""), intervals, workPct, SwimFormatters.formatDuration(restDur))
                ))
            } else {
                list.append(CoachInsight(
                    icon: "timer",
                    accentHex: "#6366F1",
                    title: NSLocalizedString("insight.rest_ratio_title", comment: ""),
                    detail: String(format: NSLocalizedString("insight.rest_ratio_body", comment: ""), workPct, SwimFormatters.formatDuration(restDur))
                ))
            }
        }

        if list.isEmpty {
            list.append(CoachInsight(
                icon: "checkmark.seal.fill",
                accentHex: "#06B6D4",
                title: NSLocalizedString("insight.solid_session_title", comment: ""),
                detail: NSLocalizedString("insight.solid_session_body", comment: "")
            ))
        }
        return DiagnosticResult(
            insights: Array(list.prefix(4)),
            hasStrokeBreakdown: hasStrokeBreakdown,
            hasAerobicFade: hasAerobicFade
        )
    }

    private static func buildNextSwimFocus(
        session: SwimSession,
        activeLaps: [SwimLap],
        totalDist: Double,
        primaryStroke: SwimStrokeStyle,
        avgPacePer100: Double?,
        hasStrokeBreakdown: Bool,
        hasAerobicFade: Bool,
        unit: SwimUnitSystem
    ) -> NextSwimFocus? {
        guard totalDist >= 200, let pace100 = avgPacePer100, pace100 >= 45, pace100 <= 360 else {
            return nil
        }
        let cssPace = max(60.0, min(260.0, pace100 * 0.97))
        let cssLabel = "\(SwimFormatters.formatPace(cssPace))\(unit.paceUnitLabel)"
        let repUnit = unit.shortUnit
        let strokeName = primaryStroke.localizedTitle

        if hasStrokeBreakdown {
            let avgStrokes = activeLaps.compactMap(\.strokeCount).filter { $0 > 0 }
            let targetStrokes = avgStrokes.isEmpty
                ? 16
                : max(8, Int((Double(avgStrokes.reduce(0, +)) / Double(avgStrokes.count)).rounded()) - 1)
            return NextSwimFocus(
                title: NSLocalizedString("next_focus.drill_title", comment: ""),
                mainSet: String(format: NSLocalizedString("next_focus.drill_set", comment: ""), repUnit, strokeName),
                targetCue: String(format: NSLocalizedString("next_focus.drill_cue", comment: ""), targetStrokes)
            )
        } else if hasAerobicFade {
            return NextSwimFocus(
                title: NSLocalizedString("next_focus.css_title", comment: ""),
                mainSet: String(format: NSLocalizedString("next_focus.css_set", comment: ""), repUnit, strokeName, cssLabel),
                targetCue: NSLocalizedString("next_focus.css_cue", comment: "")
            )
        } else {
            let startLabel = "\(SwimFormatters.formatPace(cssPace + 3.0))\(unit.paceUnitLabel)"
            let finishLabel = "\(SwimFormatters.formatPace(max(55.0, cssPace - 2.0)))\(unit.paceUnitLabel)"
            return NextSwimFocus(
                title: NSLocalizedString("next_focus.build_title", comment: ""),
                mainSet: String(format: NSLocalizedString("next_focus.build_set", comment: ""), repUnit, strokeName),
                targetCue: String(format: NSLocalizedString("next_focus.build_cue", comment: ""), startLabel, finishLabel)
            )
        }
    }

    private static func dominantStrokeLite(_ session: SwimSession) -> SwimStrokeStyle? {
        let active = session.laps.filter { !$0.isRest && $0.distanceMeters > 0 }
        guard !active.isEmpty else { return nil }
        let grouped = Dictionary(grouping: active, by: \.strokeStyle)
        return grouped.max { lhs, rhs in
            lhs.value.reduce(0) { $0 + $1.distanceMeters } < rhs.value.reduce(0) { $0 + $1.distanceMeters }
        }?.key
    }

    private static func analyzeLiteSwolf(_ session: SwimSession) -> Double? {
        let poolLen = session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0
        let vals = session.laps.compactMap { validSwolf(for: $0, poolLengthMeters: poolLen) }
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
                let sessionPoolLen = s.poolLengthMeters > 0 ? s.poolLengthMeters : 25.0
                if let sw = validSwolf(for: lap, poolLengthMeters: sessionPoolLen) {
                    if bestSwolf == nil || sw < bestSwolf! {
                        bestSwolf = sw
                        bestSwolfStroke = lap.strokeStyle
                        bestSwolfID = s.id
                        bestSwolfPoolLen = sessionPoolLen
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

    static func formatCompactDateTime(_ date: Date, now: Date = Date()) -> String {
        let datePart = formatCompactDate(date, now: now)
        let timePart = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        return "\(datePart) \(timePart)"
    }

    static func formatDetailDateTimeRange(start: Date, end: Date) -> String {
        let datePart = start.formatted(date: .abbreviated, time: .omitted)
        let startTime = start.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        if end.timeIntervalSince(start) >= 60 {
            let endTime = end.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            return "\(datePart) · \(startTime)–\(endTime)"
        }
        return "\(datePart) · \(startTime)"
    }
}

// MARK: - Historical Period Aggregation (Month / Quarter / Year) & Monthly Log Grouping

enum SwimHistoryPeriodKind: String, CaseIterable, Identifiable {
    case month
    case quarter
    case year

    var id: String { rawValue }

    var localizedShortTitle: String {
        switch self {
        case .month: return NSLocalizedString("period.month", comment: "")
        case .quarter: return NSLocalizedString("period.quarter", comment: "")
        case .year: return NSLocalizedString("period.year", comment: "")
        }
    }
}

struct SwimPeriodBucket: Identifiable, Equatable {
    let id: String
    let label: String
    let distanceMeters: Double
    let sessionCount: Int
    let isHighlight: Bool
}

struct SwimPeriodSummary {
    let kind: SwimHistoryPeriodKind
    let referenceDate: Date
    let interval: DateInterval
    let title: String
    let isCurrentPeriod: Bool
    let canStepForward: Bool
    let totalDistanceMeters: Double
    let totalActiveDurationSeconds: Double
    let totalCaloriesKcal: Double
    let sessionCount: Int
    let averageSwolf: Int?
    let goalMeters: Double
    let goalProgress: Double
    let buckets: [SwimPeriodBucket]
    let periodSessions: [SwimSession]
}

struct SwimMonthSection: Identifiable {
    let id: String
    let title: String
    let totalDistanceMeters: Double
    let sessions: [SwimSession]
}

enum SwimPeriodEngine {
    static func periodInterval(
        for kind: SwimHistoryPeriodKind,
        containing date: Date,
        calendar: Calendar = .current
    ) -> DateInterval {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)

        switch kind {
        case .month:
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? date
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 86_400)
            return DateInterval(start: start, end: end)
        case .quarter:
            let qStartMonth = ((month - 1) / 3) * 3 + 1
            let start = calendar.date(from: DateComponents(year: year, month: qStartMonth, day: 1)) ?? date
            let end = calendar.date(byAdding: .month, value: 3, to: start) ?? start.addingTimeInterval(90 * 86_400)
            return DateInterval(start: start, end: end)
        case .year:
            let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? date
            let end = calendar.date(byAdding: .year, value: 1, to: start) ?? start.addingTimeInterval(365 * 86_400)
            return DateInterval(start: start, end: end)
        }
    }

    static func steppedDate(
        from date: Date,
        kind: SwimHistoryPeriodKind,
        delta: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let baseInterval = periodInterval(for: kind, containing: date, calendar: calendar)
        let moved: Date
        switch kind {
        case .month:
            moved = calendar.date(byAdding: .month, value: delta, to: baseInterval.start) ?? date
        case .quarter:
            moved = calendar.date(byAdding: .month, value: delta * 3, to: baseInterval.start) ?? date
        case .year:
            moved = calendar.date(byAdding: .year, value: delta, to: baseInterval.start) ?? date
        }
        let currentInterval = periodInterval(for: kind, containing: now, calendar: calendar)
        if moved >= currentInterval.start {
            return currentInterval.start
        }
        return moved
    }

    /// Snaps to the most recent session's date when the active period is empty so imported historical swims appear immediately.
    static func recommendedAnchorDate(
        sessions: [SwimSession],
        kind: SwimHistoryPeriodKind,
        currentAnchor: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let interval = periodInterval(for: kind, containing: currentAnchor, calendar: calendar)
        if sessions.contains(where: { $0.startDate >= interval.start && $0.startDate < interval.end }) {
            return currentAnchor
        }
        return sessions.max(by: { $0.startDate < $1.startDate })?.startDate ?? currentAnchor
    }

    static func periodTitle(
        for kind: SwimHistoryPeriodKind,
        date: Date,
        calendar: Calendar = .current
    ) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        switch kind {
        case .month:
            return date.formatted(.dateTime.year().month(.abbreviated))
        case .quarter:
            let quarter = ((month - 1) / 3) + 1
            return String(format: NSLocalizedString("period.quarter_label", comment: ""), year, quarter)
        case .year:
            return String(format: NSLocalizedString("period.year_label", comment: ""), year)
        }
    }

    static func summarize(
        sessions: [SwimSession],
        metricsByID: [String: SwimSessionMetrics],
        kind: SwimHistoryPeriodKind,
        referenceDate: Date,
        monthlyGoalMeters: Double,
        unit: SwimUnitSystem,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> SwimPeriodSummary {
        let interval = periodInterval(for: kind, containing: referenceDate, calendar: calendar)
        let currentInterval = periodInterval(for: kind, containing: now, calendar: calendar)
        let isCurrent = interval.start == currentInterval.start
        let canForward = interval.start < currentInterval.start

        let matching = sessions
            .filter { $0.startDate >= interval.start && $0.startDate < interval.end }
            .sorted { $0.startDate < $1.startDate }

        var totalDist = 0.0
        var totalActive = 0.0
        var totalKcal = 0.0
        var swolfs: [Double] = []

        for s in matching {
            let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
            totalDist += m.totalDistanceMeters
            totalActive += m.activeDurationSeconds
            if let kcal = s.activeEnergyKcal, kcal > 0 {
                totalKcal += kcal
            }
            if let sw = m.averageSwolf {
                swolfs.append(sw)
            }
        }

        let avgSwolf: Int? = swolfs.isEmpty ? nil : Int((swolfs.reduce(0, +) / Double(swolfs.count)).rounded())
        let goalMultiplier: Double = {
            switch kind {
            case .month: return 1.0
            case .quarter: return 3.0
            case .year: return 12.0
            }
        }()
        let goalMeters = max(1.0, monthlyGoalMeters * goalMultiplier)
        let progress = min(1.0, totalDist / goalMeters)

        let buckets = buildBuckets(
            kind: kind,
            interval: interval,
            periodSessions: matching,
            metricsByID: metricsByID,
            unit: unit,
            calendar: calendar
        )

        return SwimPeriodSummary(
            kind: kind,
            referenceDate: interval.start,
            interval: interval,
            title: periodTitle(for: kind, date: interval.start, calendar: calendar),
            isCurrentPeriod: isCurrent,
            canStepForward: canForward,
            totalDistanceMeters: totalDist,
            totalActiveDurationSeconds: totalActive,
            totalCaloriesKcal: totalKcal,
            sessionCount: matching.count,
            averageSwolf: avgSwolf,
            goalMeters: goalMeters,
            goalProgress: progress,
            buckets: buckets,
            periodSessions: matching.reversed()
        )
    }

    private static func buildBuckets(
        kind: SwimHistoryPeriodKind,
        interval: DateInterval,
        periodSessions: [SwimSession],
        metricsByID: [String: SwimSessionMetrics],
        unit: SwimUnitSystem,
        calendar: Calendar
    ) -> [SwimPeriodBucket] {
        switch kind {
        case .month:
            if periodSessions.isEmpty {
                return (1...4).map { wk in
                    SwimPeriodBucket(id: "w\(wk)", label: "W\(wk)", distanceMeters: 0, sessionCount: 0, isHighlight: false)
                }
            }
            if periodSessions.count <= 10 {
                let latestID = periodSessions.last?.id
                var totalPerDay: [String: Int] = [:]
                for s in periodSessions {
                    let key = "\(calendar.component(.month, from: s.startDate))/\(calendar.component(.day, from: s.startDate))"
                    totalPerDay[key, default: 0] += 1
                }
                var seenPerDay: [String: Int] = [:]
                return periodSessions.enumerated().map { idx, s in
                    let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
                    let dayStr = "\(calendar.component(.month, from: s.startDate))/\(calendar.component(.day, from: s.startDate))"
                    seenPerDay[dayStr, default: 0] += 1
                    let seq = seenPerDay[dayStr] ?? 1
                    let label = (totalPerDay[dayStr] ?? 1) > 1 ? "\(dayStr)·\(seq)" : dayStr
                    return SwimPeriodBucket(
                        id: "s-\(idx)-\(s.id)",
                        label: label,
                        distanceMeters: m.totalDistanceMeters,
                        sessionCount: 1,
                        isHighlight: s.id == latestID
                    )
                }
            } else {
                // High-frequency month (>10 swims): aggregate cleanly by week-of-month (W1..W5)
                var distByWeek: [Int: Double] = [:]
                var countByWeek: [Int: Int] = [:]
                var maxWeek = 4
                for s in periodSessions {
                    let day = calendar.component(.day, from: s.startDate)
                    let wk = min(5, max(1, ((day - 1) / 7) + 1))
                    maxWeek = max(maxWeek, wk)
                    let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
                    distByWeek[wk, default: 0] += m.totalDistanceMeters
                    countByWeek[wk, default: 0] += 1
                }
                let bestDist = distByWeek.values.max() ?? 0
                return (1...maxWeek).map { wk in
                    let d = distByWeek[wk] ?? 0
                    return SwimPeriodBucket(
                        id: "w\(wk)",
                        label: "W\(wk)",
                        distanceMeters: d,
                        sessionCount: countByWeek[wk] ?? 0,
                        isHighlight: d > 0 && d == bestDist
                    )
                }
            }

        case .quarter:
            let startMonth = calendar.component(.month, from: interval.start)
            let year = calendar.component(.year, from: interval.start)
            var distByMonth: [Int: Double] = [:]
            var countByMonth: [Int: Int] = [:]
            for s in periodSessions {
                let mo = calendar.component(.month, from: s.startDate)
                let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
                distByMonth[mo, default: 0] += m.totalDistanceMeters
                countByMonth[mo, default: 0] += 1
            }
            let bestDist = distByMonth.values.max() ?? 0
            return (0..<3).map { offset in
                let mo = startMonth + offset
                let dDate = calendar.date(from: DateComponents(year: year, month: mo, day: 1)) ?? interval.start
                let d = distByMonth[mo] ?? 0
                return SwimPeriodBucket(
                    id: "q-\(year)-\(mo)",
                    label: dDate.formatted(.dateTime.month(.abbreviated)),
                    distanceMeters: d,
                    sessionCount: countByMonth[mo] ?? 0,
                    isHighlight: d > 0 && d == bestDist
                )
            }

        case .year:
            let year = calendar.component(.year, from: interval.start)
            var distByMonth: [Int: Double] = [:]
            var countByMonth: [Int: Int] = [:]
            for s in periodSessions {
                let mo = calendar.component(.month, from: s.startDate)
                let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
                distByMonth[mo, default: 0] += m.totalDistanceMeters
                countByMonth[mo, default: 0] += 1
            }
            let bestDist = distByMonth.values.max() ?? 0
            return (1...12).map { mo in
                let d = distByMonth[mo] ?? 0
                return SwimPeriodBucket(
                    id: "y-\(year)-\(mo)",
                    label: "\(mo)",
                    distanceMeters: d,
                    sessionCount: countByMonth[mo] ?? 0,
                    isHighlight: d > 0 && d == bestDist
                )
            }
        }
    }

    static func groupByMonth(
        sessions: [SwimSession],
        metricsByID: [String: SwimSessionMetrics],
        unit: SwimUnitSystem,
        calendar: Calendar = .current
    ) -> [SwimMonthSection] {
        var order: [String] = []
        var grouped: [String: (date: Date, distance: Double, items: [SwimSession])] = [:]

        for s in sessions {
            let y = calendar.component(.year, from: s.startDate)
            let m = calendar.component(.month, from: s.startDate)
            let key = String(format: "%04d-%02d", y, m)
            let metrics = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s, allSessions: [], unit: unit)
            if grouped[key] == nil {
                order.append(key)
                let anchor = calendar.date(from: DateComponents(year: y, month: m, day: 1)) ?? s.startDate
                grouped[key] = (date: anchor, distance: metrics.totalDistanceMeters, items: [s])
            } else {
                grouped[key]?.distance += metrics.totalDistanceMeters
                grouped[key]?.items.append(s)
            }
        }

        return order.compactMap { key in
            guard let entry = grouped[key] else { return nil }
            let title = entry.date.formatted(.dateTime.year().month(.abbreviated))
            return SwimMonthSection(
                id: key,
                title: title,
                totalDistanceMeters: entry.distance,
                sessions: entry.items
            )
        }
    }
}
