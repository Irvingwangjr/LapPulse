import Foundation
import HealthKit
import Observation
import QuartzCore
import SwiftData

@MainActor
@Observable
final class SwimRepository {
    private let healthStore = HKHealthStore()
    private var observerQuery: HKObserverQuery?
    private var lastAutoSyncAttempt: Date?
    private var feedbackDismissTask: Task<Void, Never>?

    private enum Keys {
        static let lastSyncedAt = "healthkit.lastSyncedAt"
    }

    private(set) var healthKitSessions: [SwimSession] = []
    private(set) var isLoading = false
    private(set) var isHealthKitAuthorized = false
    private(set) var lastSyncedAt: Date?
    private(set) var statusMessage: String?
    var syncFeedbackMessage: String?
    var syncFeedbackIsPositive: Bool = true

    var useDemoData: Bool = false

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    init() {
        let ts = UserDefaults.standard.double(forKey: Keys.lastSyncedAt)
        if ts > 0 {
            lastSyncedAt = Date(timeIntervalSince1970: ts)
        }
        #if targetEnvironment(simulator)
        useDemoData = true
        #endif
    }

    func dismissSyncFeedback() {
        feedbackDismissTask?.cancel()
        syncFeedbackMessage = nil
    }

    private func postSyncFeedback(_ message: String, positive: Bool) {
        feedbackDismissTask?.cancel()
        syncFeedbackIsPositive = positive
        syncFeedbackMessage = message
        feedbackDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.6))
            guard !Task.isCancelled else { return }
            syncFeedbackMessage = nil
        }
    }

    /// Registers a live HealthKit observer so newly synced Apple Watch / Garmin swims appear automatically while the app is open.
    func startObservingHealthKitWorkouts() {
        guard HKHealthStore.isHealthDataAvailable(), observerQuery == nil else { return }
        let predicate = HKQuery.predicateForWorkouts(with: .swimming)
        let query = HKObserverQuery(sampleType: .workoutType(), predicate: predicate) { [weak self] _, completionHandler, error in
            defer { completionHandler() }
            guard error == nil else { return }
            Task { @MainActor [weak self] in
                await self?.fetchHealthKitSwims(userInitiated: false)
            }
        }
        observerQuery = query
        healthStore.execute(query)
    }

    /// Silent foreground auto-sync (throttled to 15s) — pulls new Apple Watch/Health swims without showing permission dialogs or toasts.
    func autoSyncIfEligible() async {
        guard HKHealthStore.isHealthDataAvailable(), !isLoading else { return }
        if let last = lastAutoSyncAttempt, Date().timeIntervalSince(last) < 15 {
            return
        }
        lastAutoSyncAttempt = Date()
        await fetchHealthKitSwims(userInitiated: false)
    }

    func requestHealthKitAndSync() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            let msg = NSLocalizedString("health.unavailable", comment: "")
            statusMessage = msg
            useDemoData = true
            postSyncFeedback(msg, positive: false)
            LapTelemetry.track("healthkit_auth_result", properties: ["status": "unavailable"])
            LapObservability.log("healthkit", level: .warn, "HealthKit unavailable on device")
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
            LapTelemetry.track("healthkit_auth_result", properties: ["status": "requested"])
            LapObservability.log("healthkit", level: .info, "HealthKit authorization completed")
            startObservingHealthKitWorkouts()
            await fetchHealthKitSwims(userInitiated: true)
        } catch {
            statusMessage = error.localizedDescription
            postSyncFeedback(error.localizedDescription, positive: false)
            LapTelemetry.track("healthkit_auth_result", properties: ["status": "error"])
            LapObservability.captureError("healthkit", error, context: "requestAuthorization failed")
        }
    }

    func fetchHealthKitSwims(limit: Int = 120, userInitiated: Bool = false) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let wasLoading = isLoading
        if !wasLoading { isLoading = true }
        defer { if !wasLoading { isLoading = false } }

        let syncStartedAt = CACurrentMediaTime()
        let previousIDs = Set(healthKitSessions.map(\.id))
        let predicate = HKQuery.predicateForWorkouts(with: .swimming)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let workouts: [HKWorkout] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: .workoutType(),
                predicate: predicate,
                limit: limit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    let nsError = error as NSError
                    let isExpectedPreAuth = !userInitiated
                        && nsError.domain == HKErrorDomain
                        && nsError.code == HKError.errorAuthorizationNotDetermined.rawValue
                    Task { @MainActor in
                        if isExpectedPreAuth {
                            LapObservability.log("healthkit", level: .debug, "HealthKit authorization not determined yet during background auto-sync")
                        } else {
                            LapObservability.captureError("healthkit", error, context: "HKSampleQuery swimming workouts")
                        }
                    }
                }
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
        let now = Date()
        lastSyncedAt = now
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Keys.lastSyncedAt)

        let elapsedMs = Int(((CACurrentMediaTime() - syncStartedAt) * 1000).rounded())
        LapTelemetry.track("healthkit_sync_completed", properties: [
            "user_initiated": userInitiated,
            "elapsed_ms": elapsedMs
        ])
        LapObservability.log("healthkit", level: .info, "HealthKit sync completed", attributes: [
            "user_initiated": String(userInitiated),
            "elapsed_ms": String(elapsedMs)
        ])

        if !parsed.isEmpty {
            useDemoData = false
        }

        if userInitiated {
            let newCount = parsed.filter { !previousIDs.contains($0.id) }.count
            if newCount > 0 {
                PoolHaptics.notify(.success)
                postSyncFeedback(
                    String(format: NSLocalizedString("health.sync_new", comment: ""), newCount),
                    positive: true
                )
            } else if !parsed.isEmpty {
                PoolHaptics.impact(.light)
                postSyncFeedback(
                    String(format: NSLocalizedString("health.sync_up_to_date", comment: ""), parsed.count),
                    positive: true
                )
            } else {
                PoolHaptics.impact(.light)
                postSyncFeedback(
                    NSLocalizedString("health.sync_empty", comment: ""),
                    positive: false
                )
            }
        }
    }

    func combinedSessions(
        manualRecords: [ManualSwimRecord],
        overrides: [SwimWorkoutOverride]
    ) -> [SwimSession] {
        let overrideMap = Dictionary(uniqueKeysWithValues: overrides.map { ($0.workoutID, $0) })
        let manualSessions = manualRecords.map { $0.toSwimSession() }
        var base: [SwimSession] = healthKitSessions + manualSessions

        if useDemoData {
            base += SampleSwimData.buildSessions()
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
