import Foundation

/// HealthKit-free mirror of an `HKWorkoutEvent`, so lap reconstruction can be unit tested.
struct SwimWorkoutEventInput: Hashable {
    enum Kind: Hashable {
        case lap
        case segment
        case other
    }

    let kind: Kind
    let start: Date
    let end: Date
    /// Raw `HKSwimmingStrokeStyle` value from event metadata, if any.
    let strokeStyleRaw: Int?
}

/// HealthKit-free mirror of an `HKQuantitySample` (value already converted:
/// strokes in count, distance in meters, heart rate in bpm).
struct SwimQuantitySampleInput: Hashable {
    let start: Date
    let end: Date
    let value: Double
    let strokeStyleRaw: Int?

    init(start: Date, end: Date, value: Double, strokeStyleRaw: Int? = nil) {
        self.start = start
        self.end = end
        self.value = value
        self.strokeStyleRaw = strokeStyleRaw
    }
}

enum SwimLapParser {
    /// Apple Watch pool swims write one `.lap` event per pool length AND `.segment`
    /// events spanning each set of several lengths. Using both double counts every set,
    /// so only `.lap` events are used; `.segment` events are a fallback for writers
    /// that record no `.lap` events at all.
    static func selectLapEvents(_ events: [SwimWorkoutEventInput]) -> [SwimWorkoutEventInput] {
        let sorted = events.sorted { $0.start < $1.start }
        let laps = sorted.filter { $0.kind == .lap }
        if !laps.isEmpty { return laps }
        return sorted.filter { $0.kind == .segment }
    }

    /// Builds laps from workout events. Returns an empty array when there are no
    /// usable lap/segment events so callers can apply their own fallbacks.
    static func buildLaps(
        events: [SwimWorkoutEventInput],
        strokeSamples: [SwimQuantitySampleInput],
        distanceSamples: [SwimQuantitySampleInput],
        heartRateSamples: [SwimQuantitySampleInput],
        lapLengthMeters: Double,
        mapStrokeStyle: (Int?) -> SwimStrokeStyle
    ) -> [SwimLap] {
        let lapEvents = selectLapEvents(events)
        var laps: [SwimLap] = []
        laps.reserveCapacity(lapEvents.count)

        for (idx, ev) in lapEvents.enumerated() {
            let start = ev.start
            let end = ev.end
            let dur = max(1, end.timeIntervalSince(start))

            let windowStart = start.addingTimeInterval(-1)
            let windowEnd = end.addingTimeInterval(1)

            let matchingStrokes = strokeSamples.filter { $0.start >= windowStart && $0.end <= windowEnd }
            let strokesSum = Int(matchingStrokes.reduce(0.0) { $0 + $1.value }.rounded())

            let matchingDist = distanceSamples.filter { $0.start >= windowStart && $0.end <= windowEnd }
            let distSum = matchingDist.reduce(0.0) { $0 + $1.value }
            let resolvedDist = distSum > 0 ? distSum : (lapLengthMeters > 0 ? lapLengthMeters : 0)

            let strokeRaw = ev.strokeStyleRaw ?? matchingStrokes.first?.strokeStyleRaw
            let style = mapStrokeStyle(strokeRaw)

            let lapHRs = heartRateSamples.filter { $0.start >= start && $0.start <= end }.map(\.value)
            let lapAvgHR = lapHRs.isEmpty ? nil : lapHRs.reduce(0, +) / Double(lapHRs.count)

            let isRest = resolvedDist < 1 && strokesSum == 0
            laps.append(SwimLap(
                index: idx + 1,
                distanceMeters: isRest ? 0 : resolvedDist,
                durationSeconds: dur,
                strokeCount: strokesSum > 0 ? strokesSum : nil,
                strokeStyle: style,
                averageHeartRate: lapAvgHR,
                isRest: isRest
            ))
        }
        return laps
    }
}
