import Foundation
import SwiftData
import SwiftUI

enum SwimUnitSystem: String, CaseIterable, Identifiable, Codable {
    case metric
    case imperial

    var id: String { rawValue }

    static var systemDefault: SwimUnitSystem {
        Locale.current.measurementSystem == .us ? .imperial : .metric
    }

    var shortUnit: String {
        self == .metric ? "m" : "yd"
    }

    var paceUnitLabel: String {
        self == .metric ? "/100m" : "/100yd"
    }

    var longUnit: String {
        self == .metric ? "km" : "mi"
    }

    var localizedTitle: String {
        switch self {
        case .metric: return NSLocalizedString("unit.metric", comment: "")
        case .imperial: return NSLocalizedString("unit.imperial", comment: "")
        }
    }

    func convertMeters(_ meters: Double) -> Double {
        self == .metric ? meters : meters * 1.0936133
    }

    func metersFromDisplay(_ value: Double) -> Double {
        self == .metric ? value : value / 1.0936133
    }

    func convertLongDistance(_ meters: Double) -> Double {
        self == .metric ? (meters / 1000.0) : (meters / 1609.344)
    }

    func formatDistance(_ meters: Double) -> String {
        let val = Int(convertMeters(meters).rounded())
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        let num = fmt.string(from: NSNumber(value: val)) ?? "\(val)"
        return "\(num) \(shortUnit)"
    }

    func formatShortPoolLength(_ meters: Double) -> String {
        // Real pools have fixed physical dimensions: never show fractional conversions like "27.3 yd" or "54.7 yd".
        if abs(meters - 25.0) < 0.3 {
            return "25 m"
        }
        if abs(meters - 50.0) < 0.3 {
            return "50 m"
        }
        if abs(meters - 22.86) < 0.5 {
            return "25 yd"
        }
        if abs(meters - 33.33) < 0.4 {
            return "33.3 m"
        }
        let val = convertMeters(meters)
        if abs(val - val.rounded()) < 0.15 {
            return "\(Int(val.rounded())) \(shortUnit)"
        }
        return String(format: "%.1f %@", val, shortUnit)
    }
}

enum SwimStrokeStyle: String, CaseIterable, Identifiable, Codable {
    case freestyle
    case breaststroke
    case backstroke
    case butterfly
    case kickboard
    case mixed

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .freestyle: return NSLocalizedString("stroke.freestyle", comment: "")
        case .breaststroke: return NSLocalizedString("stroke.breaststroke", comment: "")
        case .backstroke: return NSLocalizedString("stroke.backstroke", comment: "")
        case .butterfly: return NSLocalizedString("stroke.butterfly", comment: "")
        case .kickboard: return NSLocalizedString("stroke.kickboard", comment: "")
        case .mixed: return NSLocalizedString("stroke.mixed", comment: "")
        }
    }

    var sfSymbol: String {
        switch self {
        case .freestyle: return "figure.pool.swim"
        case .breaststroke: return "water.waves"
        case .backstroke: return "arrow.up.and.down.circle.fill"
        case .butterfly: return "wind"
        case .kickboard: return "rectangle.fill"
        case .mixed: return "shuffle"
        }
    }

    var tintColor: Color {
        switch self {
        case .freestyle: return Color(poolHex: "#5AC8FA")    // Glacial Cyan
        case .breaststroke: return Color(poolHex: "#30D158") // Precision Jade
        case .backstroke: return Color(poolHex: "#818CF8")   // Periwinkle Indigo
        case .butterfly: return Color(poolHex: "#E5C07B")    // Champagne Gold
        case .kickboard: return Color(poolHex: "#F472B6")    // Rose Quartz
        case .mixed: return Color(poolHex: "#94A3B8")        // Brushed Titanium
        }
    }

    /// Relative speed multiplier vs Freestyle (used to proportionally distribute active time across mixed-stroke manual sets)
    var relativeTimeWeight: Double {
        switch self {
        case .freestyle: return 1.00
        case .backstroke: return 1.08
        case .butterfly: return 1.12
        case .breaststroke: return 1.24
        case .kickboard: return 1.38
        case .mixed: return 1.12
        }
    }
}

// MARK: - Rich Swim Session Metadata (Multi-Stroke Sets, Effort RPE, Gear Tags)

struct ManualSwimSegment: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var strokeStyle: SwimStrokeStyle
    var distanceMeters: Double
    var durationSeconds: Double?
    var strokesPerLap: Int?
}

enum SwimEffortLevel: Int, CaseIterable, Identifiable, Codable {
    case easy = 1
    case aerobic = 2
    case tempo = 3
    case hard = 4
    case max = 5

    var id: Int { rawValue }

    var localizedTitle: String {
        switch self {
        case .easy: return NSLocalizedString("rpe.level_1", comment: "")
        case .aerobic: return NSLocalizedString("rpe.level_2", comment: "")
        case .tempo: return NSLocalizedString("rpe.level_3", comment: "")
        case .hard: return NSLocalizedString("rpe.level_4", comment: "")
        case .max: return NSLocalizedString("rpe.level_5", comment: "")
        }
    }

    var tintColor: Color {
        switch self {
        case .easy: return Color(poolHex: "#5AC8FA")
        case .aerobic: return Color(poolHex: "#30D158")
        case .tempo: return Color(poolHex: "#0A84FF")
        case .hard: return Color(poolHex: "#E5C07B")
        case .max: return Color(poolHex: "#FF453A")
        }
    }
}

enum SwimGearTag: String, CaseIterable, Identifiable, Codable {
    case kickboard
    case paddles
    case fins
    case pullBuoy
    case snorkel
    case wetsuit

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .kickboard: return "rectangle.roundedtop.fill"
        case .paddles: return "hand.raised.fill"
        case .fins: return "shoeprints.fill"
        case .pullBuoy: return "figure.pool.swim"
        case .snorkel: return "lungs.fill"
        case .wetsuit: return "water.waves"
        }
    }

    var localizedTitle: String {
        switch self {
        case .kickboard: return NSLocalizedString("gear.kickboard", comment: "")
        case .paddles: return NSLocalizedString("gear.paddles", comment: "")
        case .fins: return NSLocalizedString("gear.fins", comment: "")
        case .pullBuoy: return NSLocalizedString("gear.pull_buoy", comment: "")
        case .snorkel: return NSLocalizedString("gear.snorkel", comment: "")
        case .wetsuit: return NSLocalizedString("gear.wetsuit", comment: "")
        }
    }

    static func decodeCSV(_ csv: String?) -> [SwimGearTag] {
        guard let csv, !csv.isEmpty else { return [] }
        return csv.split(separator: ",").compactMap { SwimGearTag(rawValue: String($0)) }
    }

    static func encodeCSV(_ tags: [SwimGearTag]) -> String? {
        guard !tags.isEmpty else { return nil }
        return tags.map(\.rawValue).joined(separator: ",")
    }
}

enum SwimHeartRateZone: Int, CaseIterable, Identifiable {
    case z1 = 1
    case z2 = 2
    case z3 = 3
    case z4 = 4
    case z5 = 5

    var id: Int { rawValue }

    var shortLabel: String { "Z\(rawValue)" }

    var localizedName: String {
        switch self {
        case .z1: return NSLocalizedString("hr.zone_1", comment: "")
        case .z2: return NSLocalizedString("hr.zone_2", comment: "")
        case .z3: return NSLocalizedString("hr.zone_3", comment: "")
        case .z4: return NSLocalizedString("hr.zone_4", comment: "")
        case .z5: return NSLocalizedString("hr.zone_5", comment: "")
        }
    }

    var color: Color {
        switch self {
        case .z1: return Color(poolHex: "#38BDF8")
        case .z2: return Color(poolHex: "#10B981")
        case .z3: return Color(poolHex: "#F59E0B")
        case .z4: return Color(poolHex: "#F97316")
        case .z5: return Color(poolHex: "#EF4444")
        }
    }

    static func classify(bpm: Double, maxHR: Double = 190) -> SwimHeartRateZone {
        let ratio = bpm / max(120, maxHR)
        switch ratio {
        case ..<0.60: return .z1
        case ..<0.70: return .z2
        case ..<0.80: return .z3
        case ..<0.90: return .z4
        default: return .z5
        }
    }
}

enum SwimSessionSource: String, Codable {
    case appleWatch
    case garminViaHealth
    case healthKitOther
    case manual
    case sample

    var localizedBadge: String {
        switch self {
        case .appleWatch: return NSLocalizedString("source.appleWatch", comment: "")
        case .garminViaHealth: return NSLocalizedString("source.garminViaHealth", comment: "")
        case .healthKitOther: return NSLocalizedString("source.healthKitOther", comment: "")
        case .manual: return NSLocalizedString("source.manual", comment: "")
        case .sample: return NSLocalizedString("source.sample", comment: "")
        }
    }
}

struct SwimLap: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var index: Int
    var distanceMeters: Double
    var durationSeconds: Double
    var strokeCount: Int?
    var strokeStyle: SwimStrokeStyle
    var averageHeartRate: Double?
    var isRest: Bool = false
    var isUserEdited: Bool = false

    var swolf: Int? {
        guard !isRest, durationSeconds > 2, let strokes = strokeCount, strokes > 0 else {
            return nil
        }
        return Int(durationSeconds.rounded()) + strokes
    }

    var dpsMeters: Double? {
        guard !isRest, distanceMeters > 0, let strokes = strokeCount, strokes > 0 else {
            return nil
        }
        return distanceMeters / Double(strokes)
    }

    func paceSecondsPer100(unit: SwimUnitSystem) -> Double? {
        guard !isRest, distanceMeters > 1, durationSeconds > 1 else { return nil }
        let distUnits = unit.convertMeters(distanceMeters)
        guard distUnits > 1 else { return nil }
        return durationSeconds / (distUnits / 100.0)
    }
}

struct SwimSession: Identifiable, Hashable {
    let id: String
    var startDate: Date
    var endDate: Date
    var isOpenWater: Bool
    var poolLengthMeters: Double
    var source: SwimSessionSource
    var sourceName: String
    var activeEnergyKcal: Double?
    var averageHeartRate: Double?
    var maxHeartRate: Double?
    var heartRateZoneMinutes: [Int: Double]
    var laps: [SwimLap]
    var notes: String
    var hasUserEdits: Bool
    var rawDistanceMeters: Double
    var rawDurationSeconds: Double
    var isManualRecord: Bool = false
    var effortRPE: Int? = nil
    var gearTags: [SwimGearTag] = []
}

/// Non-destructive local override for HealthKit swim workouts (Lap Fixer + Stroke Fixer + Pool Length + RPE/Gear).
@Model
final class SwimWorkoutOverride {
    @Attribute(.unique) var workoutID: String
    var overridePoolLengthMeters: Double?
    var customLapsJSON: Data?
    var notes: String
    var effortRPE: Int?
    var gearTagsCSV: String?
    var updatedAt: Date

    init(
        workoutID: String,
        overridePoolLengthMeters: Double? = nil,
        customLapsJSON: Data? = nil,
        notes: String = "",
        effortRPE: Int? = nil,
        gearTagsCSV: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.workoutID = workoutID
        self.overridePoolLengthMeters = overridePoolLengthMeters
        self.customLapsJSON = customLapsJSON
        self.notes = notes
        self.effortRPE = effortRPE
        self.gearTagsCSV = gearTagsCSV
        self.updatedAt = updatedAt
    }

    func decodedLaps() -> [SwimLap]? {
        guard let data = customLapsJSON else { return nil }
        return try? JSONDecoder().decode([SwimLap].self, from: data)
    }
}

/// Pure on-device manual swim entry supporting multi-stroke sets, RPE effort & swim gear tags.
@Model
final class ManualSwimRecord {
    @Attribute(.unique) var recordID: String
    var startDate: Date
    var distanceMeters: Double
    var activeDurationSeconds: Double
    var restDurationSeconds: Double
    var poolLengthMeters: Double
    var strokeStyleRaw: String
    var averageStrokesPerLap: Int?
    var averageHeartRate: Double?
    var isOpenWater: Bool
    var notes: String
    var segmentsJSON: Data?
    var effortRPE: Int?
    var gearTagsCSV: String?

    init(
        recordID: String = "manual-\(UUID().uuidString)",
        startDate: Date = Date(),
        distanceMeters: Double,
        activeDurationSeconds: Double,
        restDurationSeconds: Double = 0,
        poolLengthMeters: Double = 25,
        strokeStyle: SwimStrokeStyle = .freestyle,
        averageStrokesPerLap: Int? = nil,
        averageHeartRate: Double? = nil,
        isOpenWater: Bool = false,
        notes: String = "",
        segments: [ManualSwimSegment]? = nil,
        effortRPE: Int? = nil,
        gearTags: [SwimGearTag] = []
    ) {
        self.recordID = recordID
        self.startDate = startDate
        self.distanceMeters = distanceMeters
        self.activeDurationSeconds = activeDurationSeconds
        self.restDurationSeconds = restDurationSeconds
        self.poolLengthMeters = poolLengthMeters
        self.strokeStyleRaw = strokeStyle.rawValue
        self.averageStrokesPerLap = averageStrokesPerLap
        self.averageHeartRate = averageHeartRate
        self.isOpenWater = isOpenWater
        self.notes = notes
        self.segmentsJSON = segments.flatMap { try? JSONEncoder().encode($0) }
        self.effortRPE = effortRPE
        self.gearTagsCSV = SwimGearTag.encodeCSV(gearTags)
    }

    func decodedSegments() -> [ManualSwimSegment] {
        if let data = segmentsJSON,
           let parsed = try? JSONDecoder().decode([ManualSwimSegment].self, from: data),
           !parsed.isEmpty {
            return parsed
        }
        let fallbackStyle = SwimStrokeStyle(rawValue: strokeStyleRaw) ?? .freestyle
        return [ManualSwimSegment(
            strokeStyle: fallbackStyle,
            distanceMeters: distanceMeters,
            durationSeconds: nil,
            strokesPerLap: averageStrokesPerLap
        )]
    }

    func toSwimSession() -> SwimSession {
        let segments = decodedSegments()
        let lapLen = max(10, poolLengthMeters)
        let totalWeighted = segments.reduce(0.0) { $0 + max(1, $1.distanceMeters) * $1.strokeStyle.relativeTimeWeight }
        var generatedLaps: [SwimLap] = []
        var lapIdx = 1

        for seg in segments where seg.distanceMeters > 0 {
            let weightShare = (seg.distanceMeters * seg.strokeStyle.relativeTimeWeight) / max(1, totalWeighted)
            let segDuration = seg.durationSeconds ?? (activeDurationSeconds * weightShare)
            let lapCount = isOpenWater ? 1 : max(1, Int((seg.distanceMeters / lapLen).rounded()))
            let perLapDist = isOpenWater ? seg.distanceMeters : (seg.distanceMeters / Double(lapCount))
            let perLapSec = max(1, segDuration / Double(lapCount))
            for _ in 0..<lapCount {
                generatedLaps.append(
                    SwimLap(
                        index: lapIdx,
                        distanceMeters: perLapDist,
                        durationSeconds: perLapSec,
                        strokeCount: seg.strokesPerLap ?? averageStrokesPerLap,
                        strokeStyle: seg.strokeStyle,
                        averageHeartRate: averageHeartRate,
                        isRest: false,
                        isUserEdited: false
                    )
                )
                lapIdx += 1
            }
        }

        if restDurationSeconds > 5 {
            generatedLaps.append(
                SwimLap(
                    index: lapIdx,
                    distanceMeters: 0,
                    durationSeconds: restDurationSeconds,
                    strokeCount: nil,
                    strokeStyle: segments.first?.strokeStyle ?? .freestyle,
                    averageHeartRate: nil,
                    isRest: true,
                    isUserEdited: false
                )
            )
        }

        let totalDist = segments.reduce(0.0) { $0 + $1.distanceMeters }
        let totalElapsed = activeDurationSeconds + restDurationSeconds
        return SwimSession(
            id: recordID,
            startDate: startDate,
            endDate: startDate.addingTimeInterval(totalElapsed),
            isOpenWater: isOpenWater,
            poolLengthMeters: poolLengthMeters,
            source: .manual,
            sourceName: NSLocalizedString("source.manual", comment: ""),
            activeEnergyKcal: (activeDurationSeconds / 60.0) * 8.5,
            averageHeartRate: averageHeartRate,
            maxHeartRate: averageHeartRate.map { $0 + 14 },
            heartRateZoneMinutes: [:],
            laps: generatedLaps,
            notes: notes,
            hasUserEdits: false,
            rawDistanceMeters: totalDist > 0 ? totalDist : distanceMeters,
            rawDurationSeconds: totalElapsed,
            isManualRecord: true,
            effortRPE: effortRPE,
            gearTags: SwimGearTag.decodeCSV(gearTagsCSV)
        )
    }
}

extension Color {
    init(poolHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
