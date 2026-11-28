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
        if self == .imperial && abs(meters - 22.86) < 0.5 {
            return "25 yd"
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
        case .freestyle: return Color(poolHex: "#06B6D4")
        case .breaststroke: return Color(poolHex: "#10B981")
        case .backstroke: return Color(poolHex: "#6366F1")
        case .butterfly: return Color(poolHex: "#F59E0B")
        case .kickboard: return Color(poolHex: "#EC4899")
        case .mixed: return Color(poolHex: "#64748B")
        }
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
}

/// Non-destructive local override for HealthKit swim workouts (Lap Fixer + Stroke Fixer + Pool Length).
@Model
final class SwimWorkoutOverride {
    @Attribute(.unique) var workoutID: String
    var overridePoolLengthMeters: Double?
    var customLapsJSON: Data?
    var notes: String
    var updatedAt: Date

    init(
        workoutID: String,
        overridePoolLengthMeters: Double? = nil,
        customLapsJSON: Data? = nil,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.workoutID = workoutID
        self.overridePoolLengthMeters = overridePoolLengthMeters
        self.customLapsJSON = customLapsJSON
        self.notes = notes
        self.updatedAt = updatedAt
    }

    func decodedLaps() -> [SwimLap]? {
        guard let data = customLapsJSON else { return nil }
        return try? JSONDecoder().decode([SwimLap].self, from: data)
    }
}

/// Pure on-device manual swim entry for swimmers logging without a watch.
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
        notes: String = ""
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
    }

    func toSwimSession() -> SwimSession {
        let style = SwimStrokeStyle(rawValue: strokeStyleRaw) ?? .freestyle
        let lapLen = max(10, poolLengthMeters)
        let lapCount = isOpenWater ? 1 : max(1, Int((distanceMeters / lapLen).rounded()))
        let perLapDist = isOpenWater ? distanceMeters : lapLen
        let perLapSec = activeDurationSeconds / Double(lapCount)
        let generatedLaps: [SwimLap] = (1...lapCount).map { idx in
            SwimLap(
                index: idx,
                distanceMeters: perLapDist,
                durationSeconds: perLapSec,
                strokeCount: averageStrokesPerLap,
                strokeStyle: style,
                averageHeartRate: averageHeartRate,
                isRest: false,
                isUserEdited: false
            )
        }
        var allLaps = generatedLaps
        if restDurationSeconds > 5 {
            allLaps.append(
                SwimLap(
                    index: lapCount + 1,
                    distanceMeters: 0,
                    durationSeconds: restDurationSeconds,
                    strokeCount: nil,
                    strokeStyle: style,
                    averageHeartRate: nil,
                    isRest: true,
                    isUserEdited: false
                )
            )
        }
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
            laps: allLaps,
            notes: notes,
            hasUserEdits: false,
            rawDistanceMeters: distanceMeters,
            rawDurationSeconds: totalElapsed,
            isManualRecord: true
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
