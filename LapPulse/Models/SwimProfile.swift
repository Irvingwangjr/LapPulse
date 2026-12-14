import Foundation
import Observation
import SwiftUI

// MARK: - Swimmer Profile Enums (100% On-Device, Zero Account)

enum SwimDeviceSource: String, CaseIterable, Identifiable {
    case appleWatch
    case garmin
    case poolManual
    case otherWatch

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .appleWatch: return "applewatch"
        case .garmin: return "watch.analog"
        case .poolManual: return "stopwatch.fill"
        case .otherWatch: return "waveform.path.ecg"
        }
    }

    var accentHex: String {
        switch self {
        case .appleWatch: return "#38BDF8"
        case .garmin: return "#22D3EE"
        case .poolManual: return "#A78BFA"
        case .otherWatch: return "#34D399"
        }
    }

    var localizedTitle: String {
        switch self {
        case .appleWatch: return NSLocalizedString("profile.device.apple_watch", comment: "")
        case .garmin: return NSLocalizedString("profile.device.garmin", comment: "")
        case .poolManual: return NSLocalizedString("profile.device.manual", comment: "")
        case .otherWatch: return NSLocalizedString("profile.device.other", comment: "")
        }
    }

    var localizedSubtitle: String {
        switch self {
        case .appleWatch: return NSLocalizedString("profile.device.apple_watch_sub", comment: "")
        case .garmin: return NSLocalizedString("profile.device.garmin_sub", comment: "")
        case .poolManual: return NSLocalizedString("profile.device.manual_sub", comment: "")
        case .otherWatch: return NSLocalizedString("profile.device.other_sub", comment: "")
        }
    }
}

enum SwimPrimaryGoal: String, CaseIterable, Identifiable {
    case fitness
    case paceAndSwolf
    case triathlon
    case habit

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .fitness: return "flame.fill"
        case .paceAndSwolf: return "gauge.with.needle.fill"
        case .triathlon: return "water.waves"
        case .habit: return "calendar.badge.checkmark"
        }
    }

    var accentHex: String {
        switch self {
        case .fitness: return "#FB923C"
        case .paceAndSwolf: return "#38BDF8"
        case .triathlon: return "#34D399"
        case .habit: return "#A78BFA"
        }
    }

    var localizedTitle: String {
        switch self {
        case .fitness: return NSLocalizedString("profile.goal.fitness", comment: "")
        case .paceAndSwolf: return NSLocalizedString("profile.goal.pace", comment: "")
        case .triathlon: return NSLocalizedString("profile.goal.triathlon", comment: "")
        case .habit: return NSLocalizedString("profile.goal.habit", comment: "")
        }
    }

    var localizedSubtitle: String {
        switch self {
        case .fitness: return NSLocalizedString("profile.goal.fitness_sub", comment: "")
        case .paceAndSwolf: return NSLocalizedString("profile.goal.pace_sub", comment: "")
        case .triathlon: return NSLocalizedString("profile.goal.triathlon_sub", comment: "")
        case .habit: return NSLocalizedString("profile.goal.habit_sub", comment: "")
        }
    }
}

enum SwimSkillLevel: String, CaseIterable, Identifiable {
    case beginner
    case intermediate
    case advanced
    case competitive

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .beginner: return "drop.fill"
        case .intermediate: return "figure.pool.swim"
        case .advanced: return "bolt.fill"
        case .competitive: return "trophy.fill"
        }
    }

    var localizedTitle: String {
        switch self {
        case .beginner: return NSLocalizedString("profile.level.beginner", comment: "")
        case .intermediate: return NSLocalizedString("profile.level.intermediate", comment: "")
        case .advanced: return NSLocalizedString("profile.level.advanced", comment: "")
        case .competitive: return NSLocalizedString("profile.level.competitive", comment: "")
        }
    }

    var localizedPaceHint: String {
        switch self {
        case .beginner: return NSLocalizedString("profile.level.beginner_hint", comment: "")
        case .intermediate: return NSLocalizedString("profile.level.intermediate_hint", comment: "")
        case .advanced: return NSLocalizedString("profile.level.advanced_hint", comment: "")
        case .competitive: return NSLocalizedString("profile.level.competitive_hint", comment: "")
        }
    }

    /// Personalized target 100m active pace in seconds
    var targetPaceSecondsPer100m: Double {
        switch self {
        case .beginner: return 145 // 2:25 / 100m
        case .intermediate: return 118 // 1:58 / 100m
        case .advanced: return 96 // 1:36 / 100m
        case .competitive: return 82 // 1:22 / 100m
        }
    }

    /// Personalized target SWOLF range for a 25m pool (scales automatically for 50m)
    func targetSwolfRange(poolLengthMeters: Double) -> ClosedRange<Int> {
        let base: ClosedRange<Int>
        switch self {
        case .beginner: base = 46...54
        case .intermediate: base = 38...45
        case .advanced: base = 32...37
        case .competitive: base = 27...32
        }
        if poolLengthMeters >= 45 {
            return (base.lowerBound * 2 - 4)...(base.upperBound * 2 - 4)
        }
        return base
    }

    var recommendedMonthlyMeters: Double {
        switch self {
        case .beginner: return 6_000
        case .intermediate: return 12_000
        case .advanced: return 20_000
        case .competitive: return 30_000
        }
    }

    /// Returns clean round monthly goal meters in the active display unit (e.g. 12,000 m or 12,000 yd instead of 13,123 yd).
    func recommendedMonthlyMeters(for unit: SwimUnitSystem) -> Double {
        unit.metersFromDisplay(recommendedMonthlyMeters)
    }

    var estimatedCaloriesPerSession: Int {
        switch self {
        case .beginner: return 320
        case .intermediate: return 460
        case .advanced: return 620
        case .competitive: return 780
        }
    }
}

// MARK: - Local Swimmer Profile Store (UserDefaults Only, 100% Private)

@MainActor
@Observable
final class SwimmerProfileStore {
    private enum Keys {
        static let device = "swimmerProfile.device"
        static let goal = "swimmerProfile.goal"
        static let favoriteStroke = "swimmerProfile.favoriteStroke"
        static let poolLengthMeters = "swimmerProfile.poolLengthMeters"
        static let skillLevel = "swimmerProfile.skillLevel"
        static let weeklySessions = "swimmerProfile.weeklySessions"
    }

    var device: SwimDeviceSource {
        didSet { UserDefaults.standard.set(device.rawValue, forKey: Keys.device) }
    }
    var goal: SwimPrimaryGoal {
        didSet { UserDefaults.standard.set(goal.rawValue, forKey: Keys.goal) }
    }
    var favoriteStroke: SwimStrokeStyle {
        didSet { UserDefaults.standard.set(favoriteStroke.rawValue, forKey: Keys.favoriteStroke) }
    }
    var poolLengthMeters: Double {
        didSet { UserDefaults.standard.set(poolLengthMeters, forKey: Keys.poolLengthMeters) }
    }
    var skillLevel: SwimSkillLevel {
        didSet { UserDefaults.standard.set(skillLevel.rawValue, forKey: Keys.skillLevel) }
    }
    var weeklySessions: Int {
        didSet { UserDefaults.standard.set(weeklySessions, forKey: Keys.weeklySessions) }
    }

    init() {
        let d = UserDefaults.standard
        self.device = SwimDeviceSource(rawValue: d.string(forKey: Keys.device) ?? "") ?? .appleWatch
        self.goal = SwimPrimaryGoal(rawValue: d.string(forKey: Keys.goal) ?? "") ?? .paceAndSwolf
        self.favoriteStroke = SwimStrokeStyle(rawValue: d.string(forKey: Keys.favoriteStroke) ?? "") ?? .freestyle
        let storedLen = d.double(forKey: Keys.poolLengthMeters)
        let defaultLen = SwimUnitSystem.systemDefault == .imperial ? 22.86 : 25.0
        self.poolLengthMeters = storedLen > 0 ? storedLen : defaultLen
        self.skillLevel = SwimSkillLevel(rawValue: d.string(forKey: Keys.skillLevel) ?? "") ?? .intermediate
        let storedSessions = d.integer(forKey: Keys.weeklySessions)
        self.weeklySessions = storedSessions > 0 ? storedSessions : 3
    }

    var targetSwolfRange: ClosedRange<Int> {
        skillLevel.targetSwolfRange(poolLengthMeters: poolLengthMeters)
    }

    var targetSwolfLabel: String {
        let r = targetSwolfRange
        return "\(r.lowerBound)–\(r.upperBound)"
    }

    func targetPaceSeconds(unit: SwimUnitSystem) -> Double {
        let base = skillLevel.targetPaceSecondsPer100m
        return unit == .imperial ? base * 0.9144 : base
    }

    var layoutConfig: SwimDashboardLayoutConfig {
        SwimDashboardLayoutConfig.resolve(goal: goal, skillLevel: skillLevel, device: device)
    }
}

// MARK: - Goal-Driven Adaptive Dashboard & Detail Layout Configuration

enum PoolHubSection: String, Identifiable, Equatable {
    case habitGrid
    case latestDebrief
    case volumeTrend

    var id: String { rawValue }
}

enum SwimDetailChipKind: String, Identifiable, Equatable {
    case swolf
    case calories
    case dps
    case heartRate

    var id: String { rawValue }
}

struct SwimDashboardLayoutConfig: Equatable {
    let goal: SwimPrimaryGoal
    let sectionOrder: [PoolHubSection]
    let showsSwolfInHeader: Bool
    let prefersManualEntry: Bool
    let defaultDetailChartMode: Int // 0 = Active Pace, 1 = SWOLF
    let detailChipOrder: [SwimDetailChipKind]

    /// Short 1-line summary describing how the app was tailored for this goal
    var localizedCustomizationSummary: String {
        switch goal {
        case .habit:
            return NSLocalizedString("profile.custom_summary.habit", comment: "")
        case .fitness:
            return NSLocalizedString("profile.custom_summary.fitness", comment: "")
        case .paceAndSwolf:
            return NSLocalizedString("profile.custom_summary.pace", comment: "")
        case .triathlon:
            return NSLocalizedString("profile.custom_summary.triathlon", comment: "")
        }
    }

    static func resolve(
        goal: SwimPrimaryGoal,
        skillLevel: SwimSkillLevel,
        device: SwimDeviceSource
    ) -> SwimDashboardLayoutConfig {
        let prefersManual = (device == .poolManual)
        switch goal {
        case .habit:
            return SwimDashboardLayoutConfig(
                goal: goal,
                sectionOrder: [.habitGrid, .latestDebrief, .volumeTrend],
                showsSwolfInHeader: false,
                prefersManualEntry: prefersManual,
                defaultDetailChartMode: 0,
                detailChipOrder: [.calories, .heartRate, .swolf, .dps]
            )
        case .fitness:
            return SwimDashboardLayoutConfig(
                goal: goal,
                sectionOrder: [.latestDebrief, .habitGrid, .volumeTrend],
                showsSwolfInHeader: false,
                prefersManualEntry: prefersManual,
                defaultDetailChartMode: 0,
                detailChipOrder: [.calories, .heartRate, .swolf, .dps]
            )
        case .paceAndSwolf:
            return SwimDashboardLayoutConfig(
                goal: goal,
                sectionOrder: [.latestDebrief, .volumeTrend, .habitGrid],
                showsSwolfInHeader: true,
                prefersManualEntry: prefersManual,
                defaultDetailChartMode: 1,
                detailChipOrder: [.swolf, .dps, .heartRate, .calories]
            )
        case .triathlon:
            return SwimDashboardLayoutConfig(
                goal: goal,
                sectionOrder: [.volumeTrend, .latestDebrief, .habitGrid],
                showsSwolfInHeader: skillLevel != .beginner,
                prefersManualEntry: prefersManual,
                defaultDetailChartMode: 0,
                detailChipOrder: [.heartRate, .swolf, .dps, .calories]
            )
        }
    }
}
