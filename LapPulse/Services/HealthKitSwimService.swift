import Foundation
import HealthKit
import Observation
import SwiftData

@MainActor
@Observable
final class SwimRepository {
    private let healthStore = HKHealthStore()

    private(set) var healthKitSessions: [SwimSession] = []
    private(set) var isLoading = false
    private(set) var isHealthKitAuthorized = false
    private(set) var statusMessage: String?

    var useDemoData: Bool = false

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    init() {
        #if targetEnvironment(simulator)
        useDemoData = true
        #endif
    }

    func requestHealthKitAndSync() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            statusMessage = NSLocalizedString("health.unavailable", comment: "")
            useDemoData = true
            return
        }

        var readTypes: Set<HKObjectType> = [HKObjectType.workoutType()]
        let ids: [HKQuantityTypeIdentifier] = [
            .distanceSwimming,
            .swimmingStrokeCount,
            .activeEnergyBurned,
            .heartRate
        ]
        for id in ids {
            if let qt = HKObjectType.quantityType(forIdentifier: id) {
                readTypes.insert(qt)
            }
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await healthStore.requestAuthorization(toShare: [], read: readTypes)
            isHealthKitAuthorized = true
            statusMessage = nil
            await fetchHealthKitSwims()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func fetchHealthKitSwims(limit: Int = 120) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        isLoading = true
        defer { isLoading = false }

        let predicate = HKQuery.predicateForWorkouts(with: .swimming)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let workouts: [HKWorkout] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: .workoutType(),
                predicate: predicate,
                limit: limit,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            healthStore.execute(query)
        }

        var parsed: [SwimSession] = []
        for workout in workouts {
            let session = await buildSession(from: workout)
            parsed.append(session)
        }
        healthKitSessions = parsed
        if !parsed.isEmpty {
            useDemoData = false
        }
    }

    func combinedSessions(
        manualRecords: [ManualSwimRecord],
        overrides: [SwimWorkoutOverride]
    ) -> [SwimSession] {
        let overrideMap = Dictionary(uniqueKeysWithValues: overrides.map { ($0.workoutID, $0) })
        let manualSessions = manualRecords.map { $0.toSwimSession() }
        var base: [SwimSession] = healthKitSessions + manualSessions

        if base.isEmpty && useDemoData {
            base = SampleSwimData.buildSessions()
        }

        let resolved: [SwimSession] = base.map { raw in
            guard let ov = overrideMap[raw.id] else { return raw }
            var copy = raw
            copy.hasUserEdits = true
            if let len = ov.overridePoolLengthMeters, len > 0 {
                copy.poolLengthMeters = len
            }
            if let customLaps = ov.decodedLaps(), !customLaps.isEmpty {
                copy.laps = customLaps
            }
            if !ov.notes.isEmpty {
                copy.notes = ov.notes
            }
            if let rpe = ov.effortRPE {
                copy.effortRPE = rpe
            }
            let ovGear = SwimGearTag.decodeCSV(ov.gearTagsCSV)
            if !ovGear.isEmpty {
                copy.gearTags = ovGear
            }
            return copy
        }

        return resolved.sorted { $0.startDate > $1.startDate }
    }

    func saveOverride(
        for session: SwimSession,
        poolLengthMeters: Double,
        laps: [SwimLap],
        notes: String,
        effortRPE: Int? = nil,
        gearTags: [SwimGearTag] = [],
        in context: ModelContext
    ) {
        let encoded = try? JSONEncoder().encode(laps)
        let gearCSV = SwimGearTag.encodeCSV(gearTags)
        let targetID = session.id
        let descriptor = FetchDescriptor<SwimWorkoutOverride>(
            predicate: #Predicate { $0.workoutID == targetID }
        )
        if let existing = try? context.fetch(descriptor).first {
            existing.overridePoolLengthMeters = poolLengthMeters
            existing.customLapsJSON = encoded
            existing.notes = notes
            existing.effortRPE = effortRPE
            existing.gearTagsCSV = gearCSV
            existing.updatedAt = Date()
        } else {
            let ov = SwimWorkoutOverride(
                workoutID: targetID,
                overridePoolLengthMeters: poolLengthMeters,
                customLapsJSON: encoded,
                notes: notes,
                effortRPE: effortRPE,
                gearTagsCSV: gearCSV
            )
            context.insert(ov)
        }
        try? context.save()
    }

    func resetOverride(for workoutID: String, in context: ModelContext) {
        let descriptor = FetchDescriptor<SwimWorkoutOverride>(
            predicate: #Predicate { $0.workoutID == workoutID }
        )
        if let existing = try? context.fetch(descriptor).first {
            context.delete(existing)
            try? context.save()
        }
    }

    // MARK: - Private HealthKit Parsing

    private func buildSession(from workout: HKWorkout) async -> SwimSession {
        let locationRaw = workout.metadata?[HKMetadataKeySwimmingLocationType] as? Int
        let isOpenWater = locationRaw == HKWorkoutSwimmingLocationType.openWater.rawValue

        let lapQuantity = workout.metadata?[HKMetadataKeyLapLength] as? HKQuantity
        let lapLengthMeters = lapQuantity?.doubleValue(for: .meter()) ?? (isOpenWater ? 0 : 25.0)

        let totalDistMeters = workout.totalDistance?.doubleValue(for: .meter()) ?? 0
        let totalEnergyKcal = workout.statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?.doubleValue(for: .kilocalorie())

        let sourceBundle = workout.sourceRevision.source.bundleIdentifier.lowercased()
        let sourceName = workout.sourceRevision.source.name
        let sourceKind: SwimSessionSource = {
            if sourceBundle.contains("apple") { return .appleWatch }
            if sourceBundle.contains("garmin") || sourceName.lowercased().contains("garmin") { return .garminViaHealth }
            return .healthKitOther
        }()

        async let strokeSamplesTask = fetchQuantitySamples(.swimmingStrokeCount, start: workout.startDate, end: workout.endDate)
        async let distSamplesTask = fetchQuantitySamples(.distanceSwimming, start: workout.startDate, end: workout.endDate)
        async let hrSamplesTask = fetchQuantitySamples(.heartRate, start: workout.startDate, end: workout.endDate)

        let strokeSamples = await strokeSamplesTask
        let distSamples = await distSamplesTask
        let hrSamples = await hrSamplesTask

        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let hrValues = hrSamples.map { $0.quantity.doubleValue(for: bpmUnit) }
        let avgHR = hrValues.isEmpty ? nil : hrValues.reduce(0, +) / Double(hrValues.count)
        let maxHR = hrValues.max()

        var zoneMinutes: [Int: Double] = [1: 0, 2: 0, 3: 0, 4: 0, 5: 0]
        if hrSamples.count >= 2 {
            for i in 0..<(hrSamples.count - 1) {
                let dt = min(30.0, max(1.0, hrSamples[i + 1].startDate.timeIntervalSince(hrSamples[i].startDate)))
                let bpm = hrSamples[i].quantity.doubleValue(for: bpmUnit)
                let z = SwimHeartRateZone.classify(bpm: bpm).rawValue
                zoneMinutes[z, default: 0] += dt / 60.0
            }
        }

        let laps = parseLaps(
            workout: workout,
            lapLengthMeters: lapLengthMeters,
            isOpenWater: isOpenWater,
            totalDistMeters: totalDistMeters,
            strokeSamples: strokeSamples,
            distSamples: distSamples,
            hrSamples: hrSamples,
            bpmUnit: bpmUnit
        )

        return SwimSession(
            id: workout.uuid.uuidString,
            startDate: workout.startDate,
            endDate: workout.endDate,
            isOpenWater: isOpenWater,
            poolLengthMeters: lapLengthMeters,
            source: sourceKind,
            sourceName: sourceName,
            activeEnergyKcal: totalEnergyKcal,
            averageHeartRate: avgHR,
            maxHeartRate: maxHR,
            heartRateZoneMinutes: zoneMinutes,
            laps: laps,
            notes: "",
            hasUserEdits: false,
            rawDistanceMeters: totalDistMeters,
            rawDurationSeconds: workout.duration
        )
    }

    private func fetchQuantitySamples(
        _ identifier: HKQuantityTypeIdentifier,
        start: Date,
        end: Date
    ) async -> [HKQuantitySample] {
        guard let qType = HKQuantityType.quantityType(forIdentifier: identifier) else { return [] }
        let pred = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        return await withCheckedContinuation { continuation in
            let q = HKSampleQuery(sampleType: qType, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(q)
        }
    }

    private func parseLaps(
        workout: HKWorkout,
        lapLengthMeters: Double,
        isOpenWater: Bool,
        totalDistMeters: Double,
        strokeSamples: [HKQuantitySample],
        distSamples: [HKQuantitySample],
        hrSamples: [HKQuantitySample],
        bpmUnit: HKUnit
    ) -> [SwimLap] {
        let eventInputs: [SwimWorkoutEventInput] = (workout.workoutEvents ?? []).map { ev in
            let kind: SwimWorkoutEventInput.Kind
            switch ev.type {
            case .lap: kind = .lap
            case .segment: kind = .segment
            default: kind = .other
            }
            return SwimWorkoutEventInput(
                kind: kind,
                start: ev.dateInterval.start,
                end: ev.dateInterval.end,
                strokeStyleRaw: ev.metadata?[HKMetadataKeySwimmingStrokeStyle] as? Int
            )
        }
        let strokeInputs = strokeSamples.map {
            SwimQuantitySampleInput(
                start: $0.startDate,
                end: $0.endDate,
                value: $0.quantity.doubleValue(for: .count()),
                strokeStyleRaw: $0.metadata?[HKMetadataKeySwimmingStrokeStyle] as? Int
            )
        }
        let distInputs = distSamples.map {
            SwimQuantitySampleInput(start: $0.startDate, end: $0.endDate, value: $0.quantity.doubleValue(for: .meter()))
        }
        let hrInputs = hrSamples.map {
            SwimQuantitySampleInput(start: $0.startDate, end: $0.endDate, value: $0.quantity.doubleValue(for: bpmUnit))
        }

        let eventLaps = SwimLapParser.buildLaps(
            events: eventInputs,
            strokeSamples: strokeInputs,
            distanceSamples: distInputs,
            heartRateSamples: hrInputs,
            lapLengthMeters: lapLengthMeters,
            mapStrokeStyle: Self.mapStrokeStyle
        )
        if !eventLaps.isEmpty {
            return eventLaps
        }

        var laps: [SwimLap] = []

        // Fallback: synthesize laps from distance samples (common for Garmin/COROS HealthKit sync)
        if !distSamples.isEmpty {
            for (idx, ds) in distSamples.enumerated() {
                let dist = ds.quantity.doubleValue(for: .meter())
                let dur = max(1, ds.endDate.timeIntervalSince(ds.startDate))
                let matchingStrokes = strokeSamples.filter { $0.startDate >= ds.startDate.addingTimeInterval(-1) && $0.endDate <= ds.endDate.addingTimeInterval(1) }
                let strokesSum = Int(matchingStrokes.reduce(0.0) { $0 + $1.quantity.doubleValue(for: .count()) }.rounded())
                let strokeRaw = matchingStrokes.first?.metadata?[HKMetadataKeySwimmingStrokeStyle] as? Int
                laps.append(SwimLap(
                    index: idx + 1,
                    distanceMeters: dist,
                    durationSeconds: dur,
                    strokeCount: strokesSum > 0 ? strokesSum : nil,
                    strokeStyle: Self.mapStrokeStyle(strokeRaw),
                    averageHeartRate: nil,
                    isRest: dist < 1
                ))
            }
            return laps
        }

        // Last-resort single summary lap if workout only recorded totals
        if totalDistMeters > 0 {
            return [SwimLap(
                index: 1,
                distanceMeters: totalDistMeters,
                durationSeconds: max(1, workout.duration),
                strokeCount: nil,
                strokeStyle: isOpenWater ? .freestyle : .mixed,
                averageHeartRate: nil,
                isRest: false
            )]
        }
        return []
    }

    nonisolated static func mapStrokeStyle(_ raw: Int?) -> SwimStrokeStyle {
        guard let raw, let hk = HKSwimmingStrokeStyle(rawValue: raw) else {
            return .freestyle
        }
        switch hk {
        case .freestyle: return .freestyle
        case .breaststroke: return .breaststroke
        case .backstroke: return .backstroke
        case .butterfly: return .butterfly
        case .kickboard: return .kickboard
        case .mixed: return .mixed
        default: return .freestyle
        }
    }
}
