import SwiftData
import SwiftUI

/// Apple-Art Dark Multi-Stroke Swim Logger (supports e.g. 200m Freestyle + 200m Breaststroke + RPE + Gear Tags)
struct ManualSwimFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SwimmerProfileStore.self) private var profileStore
    @Environment(SwimRepository.self) private var swimRepo

    let unit: SwimUnitSystem

    @State private var date: Date = Date()
    @State private var segments: [ManualSwimSegment] = [
        ManualSwimSegment(strokeStyle: .freestyle, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil),
        ManualSwimSegment(strokeStyle: .breaststroke, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil)
    ]
    @State private var activeMinutes: Int = 10
    @State private var activeSeconds: Int = 0
    @State private var restMinutes: Int = 2
    @State private var poolLengthMeters: Double = 25
    @State private var isOpenWater: Bool = false
    @State private var strokesPerLapText: String = ""
    @State private var avgHRText: String = ""
    @State private var selectedEffort: SwimEffortLevel = .tempo
    @State private var selectedGear: Set<SwimGearTag> = []
    @State private var notes: String = ""

    private var totalDistanceMeters: Double {
        segments.reduce(0) { $0 + $1.distanceMeters }
    }

    private var totalActiveSeconds: Double {
        Double(activeMinutes * 60 + activeSeconds)
    }

    private var estimatedPacePer100: Double? {
        let distUnits = unit.convertMeters(totalDistanceMeters)
        guard distUnits > 1, totalActiveSeconds > 5 else { return nil }
        return totalActiveSeconds / (distUnits / 100.0)
    }

    private var isValid: Bool {
        totalDistanceMeters >= 25 && totalActiveSeconds > 10 && !segments.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop(accent: PoolPalette.poolBlue, secondaryAccent: PoolPalette.aquaGlow)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        liveSummaryCard
                        quickTemplatesStrip
                        swimSetsBuilderCard
                        poolAndTimingCard
                        effortAndGearCard
                        optionalMetricsCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
            }
            .navigationTitle(NSLocalizedString("manual.title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("action.cancel", comment: "")) {
                        PoolHaptics.impact(.light)
                        dismiss()
                    }
                    .foregroundStyle(.white.opacity(0.75))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("action.save", comment: "")) {
                        save()
                    }
                    .font(.headline.bold())
                    .foregroundStyle(isValid ? PoolPalette.aquaGlow : .white.opacity(0.3))
                    .disabled(!isValid)
                    .accessibilityIdentifier("manualSaveButton")
                }
            }
            .onAppear {
                poolLengthMeters = profileStore.poolLengthMeters > 0 ? profileStore.poolLengthMeters : 25
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Live Multi-Stroke Telemetry Preview Card

    private var liveSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(NSLocalizedString("manual.total_preview", comment: ""))
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(1.3)
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.48))

                    Text(unit.formatDistance(totalDistanceMeters))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(NSLocalizedString("metric.active_pace", comment: ""))
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(1.1)
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.48))
                    Text("\(SwimFormatters.formatPace(estimatedPacePer100))\(unit.paceUnitLabel)")
                        .font(.title3.bold().monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(PoolPalette.aquaGlow)
                }
            }

            // Proportional Multi-Stroke Color Ribbon
            GeometryReader { geo in
                let total = max(1.0, totalDistanceMeters)
                HStack(spacing: 3) {
                    ForEach(segments) { seg in
                        let share = max(0.05, seg.distanceMeters / total)
                        Capsule()
                            .fill(seg.strokeStyle.tintColor)
                            .frame(width: max(8, (geo.size.width - CGFloat(max(0, segments.count - 1)) * 3) * share))
                    }
                }
            }
            .frame(height: 6)
            .animation(PoolMotion.snappy, value: segments)

            // Compact Stroke Legend
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(aggregatedStrokeSummary(), id: \.stroke) { item in
                        HStack(spacing: 5) {
                            Circle().fill(item.stroke.tintColor).frame(width: 7, height: 7)
                            Text("\(item.stroke.localizedTitle) \(unit.formatDistance(item.meters))")
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.82))
                        }
                    }
                }
            }
        }
        .poolCard(cornerRadius: 16, padding: 18)
    }

    // MARK: - 1-Tap Workout Templates Strip

    private var quickTemplatesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                templateChip(title: NSLocalizedString("manual.preset_mix400", comment: "")) {
                    applyTemplate(
                        sets: [(.freestyle, 200), (.breaststroke, 200)],
                        minutes: 10
                    )
                }
                templateChip(title: NSLocalizedString("manual.preset_im400", comment: "")) {
                    applyTemplate(
                        sets: [(.butterfly, 100), (.backstroke, 100), (.breaststroke, 100), (.freestyle, 100)],
                        minutes: 11
                    )
                }
                .accessibilityIdentifier("manualPreset_im400")
                templateChip(title: NSLocalizedString("manual.preset_free1000", comment: "")) {
                    applyTemplate(
                        sets: [(.freestyle, 1000)],
                        minutes: 21
                    )
                }
                templateChip(title: NSLocalizedString("manual.preset_combo1000", comment: "")) {
                    applyTemplate(
                        sets: [(.breaststroke, 200), (.freestyle, 600), (.backstroke, 200)],
                        minutes: 23
                    )
                }
            }
        }
    }

    private func templateChip(title: String, action: @escaping () -> Void) -> some View {
        Button {
            PoolHaptics.impact(.light, intensity: 0.85)
            withAnimation(PoolMotion.bouncy) { action() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(PoolPalette.aquaGlow)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(PoolPalette.abyssalCard, in: Capsule())
            .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    // MARK: - Multi-Stroke Set Builder Card

    private var swimSetsBuilderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("manual.sets_title", comment: ""))
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text(String(format: NSLocalizedString("manual.sets_count", comment: ""), segments.count))
                    .font(.caption2.bold())
                    .foregroundStyle(PoolPalette.aquaGlow)
            }

            ForEach(Array(segments.enumerated()), id: \.element.id) { idx, _ in
                segmentEditorRow(index: idx)
            }

            Button {
                PoolHaptics.impact(.medium, intensity: 0.8)
                withAnimation(PoolMotion.bouncy) {
                    let nextStroke = nextComplementaryStroke()
                    segments.append(ManualSwimSegment(strokeStyle: nextStroke, distanceMeters: 200, durationSeconds: nil, strokesPerLap: nil))
                    syncEstimatedMinutes()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "plus.circle.fill")
                        .font(.subheadline.bold())
                    Text(NSLocalizedString("manual.add_set", comment: ""))
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white.opacity(0.88))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(PoolPalette.hairline, style: StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
                )
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.97))
        }
        .poolCard(cornerRadius: 16, padding: 18)
    }

    private func segmentEditorRow(index: Int) -> some View {
        let seg = segments[index]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(seg.strokeStyle.tintColor)
                        .frame(width: 8, height: 8)
                    Text("#\(index + 1)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                }

                Spacer()

                // Compact -50 / Distance / +50 stepper
                HStack(spacing: 10) {
                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            segments[index].distanceMeters = max(50, segments[index].distanceMeters - 50)
                            syncEstimatedMinutes()
                        }
                    } label: {
                        Image(systemName: "minus")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.88))

                    Text(unit.formatDistance(seg.distanceMeters))
                        .font(.headline.bold().monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                        .frame(minWidth: 68)

                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            segments[index].distanceMeters = min(10_000, segments[index].distanceMeters + 50)
                            syncEstimatedMinutes()
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.88))
                }

                if segments.count > 1 {
                    Button {
                        PoolHaptics.impact(.light)
                        withAnimation(PoolMotion.snappy) {
                            _ = segments.remove(at: index)
                            syncEstimatedMinutes()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.bold())
                            .foregroundStyle(.white.opacity(0.45))
                            .frame(width: 26, height: 26)
                            .background(Color.white.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 4)
                }
            }

            // Stroke Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach([SwimStrokeStyle.freestyle, .breaststroke, .backstroke, .butterfly, .kickboard]) { style in
                        let isSelected = seg.strokeStyle == style
                        Button {
                            PoolHaptics.selection()
                            withAnimation(PoolMotion.snappy) {
                                segments[index].strokeStyle = style
                            }
                        } label: {
                            Text(style.localizedTitle)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(isSelected ? Color(poolHex: "#000000") : .white.opacity(0.76))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? style.tintColor : Color.white.opacity(0.07),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.94))
                    }
                }
            }

            // Quick Distance Presets (100 / 200 / 400 / 500 / 1000)
            HStack(spacing: 6) {
                ForEach([100.0, 200.0, 400.0, 500.0, 1000.0], id: \.self) { dist in
                    let isSelected = abs(seg.distanceMeters - dist) < 1
                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            segments[index].distanceMeters = dist
                            syncEstimatedMinutes()
                        }
                    } label: {
                        Text("\(Int(dist))")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.white.opacity(0.18) : Color.white.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.94))
                }
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
        )
    }

    // MARK: - Pool Length & Active/Rest Timing Card

    private var poolAndTimingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("manual.section_time", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.5))

            DatePicker(NSLocalizedString("manual.date", comment: ""), selection: $date)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .tint(PoolPalette.aquaGlow)

            Divider().overlay(Color.white.opacity(0.08))

            // Pool Length Segmented Chips
            HStack(spacing: 8) {
                poolChip(title: "25 m", selected: !isOpenWater && abs(poolLengthMeters - 25) < 0.5) {
                    isOpenWater = false; poolLengthMeters = 25
                }
                poolChip(title: "50 m", selected: !isOpenWater && abs(poolLengthMeters - 50) < 0.5) {
                    isOpenWater = false; poolLengthMeters = 50
                }
                poolChip(title: "25 yd", selected: !isOpenWater && abs(poolLengthMeters - 22.86) < 0.5) {
                    isOpenWater = false; poolLengthMeters = 22.86
                }
                poolChip(title: NSLocalizedString("pool.open_water", comment: ""), selected: isOpenWater) {
                    isOpenWater = true
                }
            }

            Divider().overlay(Color.white.opacity(0.08))

            Stepper(value: $activeMinutes, in: 0...240) {
                Text(String(format: NSLocalizedString("manual.active_min", comment: ""), activeMinutes))
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(.white)
            }
            .onChange(of: activeMinutes) { _, _ in PoolHaptics.selection() }

            Stepper(value: $activeSeconds, in: 0...55, step: 5) {
                Text(String(format: NSLocalizedString("manual.active_sec", comment: ""), activeSeconds))
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(.white)
            }
            .onChange(of: activeSeconds) { _, _ in PoolHaptics.selection() }

            Stepper(value: $restMinutes, in: 0...60) {
                Text(String(format: NSLocalizedString("manual.rest_min", comment: ""), restMinutes))
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
            }
            .onChange(of: restMinutes) { _, _ in PoolHaptics.selection() }
        }
        .poolCard(cornerRadius: 16, padding: 18)
    }

    private func poolChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            PoolHaptics.selection()
            withAnimation(PoolMotion.snappy) { action() }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? Color(poolHex: "#000000") : .white.opacity(0.75))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(selected ? Color.white : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    // MARK: - Effort RPE (1-5) & Swim Gear Tags Card

    private var effortAndGearCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("rpe.section_title", comment: ""))
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text(selectedEffort.localizedTitle)
                    .font(.caption.bold())
                    .foregroundStyle(selectedEffort.tintColor)
            }

            HStack(spacing: 8) {
                ForEach(SwimEffortLevel.allCases) { level in
                    let isSelected = selectedEffort == level
                    Button {
                        PoolHaptics.impact(.light, intensity: 0.5 + CGFloat(level.rawValue) * 0.1)
                        withAnimation(PoolMotion.snappy) { selectedEffort = level }
                    } label: {
                        Text("\(level.rawValue)")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(isSelected ? Color(poolHex: "#000000") : .white.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                isSelected ? level.tintColor : Color.white.opacity(0.07),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.93))
                }
            }

            Divider().overlay(Color.white.opacity(0.08))

            Text(NSLocalizedString("gear.section_title", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.5))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(SwimGearTag.allCases) { gear in
                    let active = selectedGear.contains(gear)
                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            if active { selectedGear.remove(gear) } else { selectedGear.insert(gear) }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: gear.icon)
                                .font(.caption2)
                            Text(gear.localizedTitle)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                        }
                        .foregroundStyle(active ? PoolPalette.abyssalBase : .white.opacity(0.74))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .padding(.horizontal, 6)
                        .background(active ? Color.white : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.94))
                }
            }
        }
        .poolCard(cornerRadius: 16, padding: 18)
    }

    // MARK: - Optional Metrics & Notes

    private var optionalMetricsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("manual.section_optional", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.5))

            HStack {
                Text(NSLocalizedString("manual.strokes_per_lap", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                TextField("14", text: $strokesPerLapText)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.white)
                    .frame(width: 72)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            HStack {
                Text(NSLocalizedString("manual.avg_hr", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                TextField("142", text: $avgHRText)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.white)
                    .frame(width: 72)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                Text("bpm").font(.caption).foregroundStyle(.white.opacity(0.5))
            }

            TextField(NSLocalizedString("manual.notes_placeholder", comment: ""), text: $notes, axis: .vertical)
                .lineLimit(2...4)
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(12)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .poolCard(cornerRadius: 16, padding: 18)
    }

    // MARK: - Helpers

    private func applyTemplate(sets: [(SwimStrokeStyle, Double)], minutes: Int) {
        segments = sets.map { ManualSwimSegment(strokeStyle: $0.0, distanceMeters: $0.1, durationSeconds: nil, strokesPerLap: nil) }
        activeMinutes = minutes
        activeSeconds = 0
    }

    private func nextComplementaryStroke() -> SwimStrokeStyle {
        let used = Set(segments.map(\.strokeStyle))
        for candidate in [SwimStrokeStyle.breaststroke, .freestyle, .backstroke, .butterfly, .kickboard] {
            if !used.contains(candidate) { return candidate }
        }
        return .freestyle
    }

    private func syncEstimatedMinutes() {
        let approxMin = max(2, Int((totalDistanceMeters / 45.0).rounded()))
        activeMinutes = min(180, approxMin)
        activeSeconds = 0
    }

    private func aggregatedStrokeSummary() -> [(stroke: SwimStrokeStyle, meters: Double)] {
        var totals: [SwimStrokeStyle: Double] = [:]
        for seg in segments {
            totals[seg.strokeStyle, default: 0] += seg.distanceMeters
        }
        return totals.map { ($0.key, $0.value) }.sorted { $0.1 > $1.1 }
    }

    private func save() {
        let activeSec = Double(activeMinutes * 60 + activeSeconds)
        let restSec = Double(restMinutes * 60)
        let strokes = Int(strokesPerLapText)
        let hr = Double(avgHRText)
        let primaryStroke = aggregatedStrokeSummary().first?.stroke ?? .freestyle

        let record = ManualSwimRecord(
            startDate: date,
            distanceMeters: totalDistanceMeters,
            activeDurationSeconds: activeSec,
            restDurationSeconds: restSec,
            poolLengthMeters: isOpenWater ? 0 : poolLengthMeters,
            strokeStyle: primaryStroke,
            averageStrokesPerLap: (strokes ?? 0) > 0 ? strokes : nil,
            averageHeartRate: (hr ?? 0) > 40 ? hr : nil,
            isOpenWater: isOpenWater,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            segments: segments,
            effortRPE: selectedEffort.rawValue,
            gearTags: SwimGearTag.allCases.filter { selectedGear.contains($0) }
        )
        modelContext.insert(record)
        try? modelContext.save()
        swimRepo.useDemoData = false
        LapTelemetry.track("manual_swim_saved", properties: [
            "segment_count": segments.count,
            "is_open_water": isOpenWater,
            "has_gear": !selectedGear.isEmpty
        ])
        LapObservability.log("manual", level: .info, "Saved manual swim record", attributes: [
            "segment_count": String(segments.count)
        ])
        PoolHaptics.notify(.success)
        dismiss()
    }
}
