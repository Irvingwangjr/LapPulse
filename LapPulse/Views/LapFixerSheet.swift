import SwiftData
import SwiftUI

/// Obsidian Dark Non-Destructive Post-Swim Lap, Stroke & Pool-Length Fixer
struct LapFixerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SwimRepository.self) private var swimRepo

    let session: SwimSession
    let unit: SwimUnitSystem

    @State private var poolLengthMeters: Double
    @State private var editableLaps: [SwimLap]
    @State private var notes: String
    @State private var bulkStroke: SwimStrokeStyle = .freestyle
    @State private var effortRPE: Int?
    @State private var selectedGear: Set<SwimGearTag>

    init(session: SwimSession, unit: SwimUnitSystem) {
        self.session = session
        self.unit = unit
        _poolLengthMeters = State(initialValue: session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0)
        _editableLaps = State(initialValue: session.laps)
        _notes = State(initialValue: session.notes)
        _effortRPE = State(initialValue: session.effortRPE)
        _selectedGear = State(initialValue: Set(session.gearTags))
    }

    private var previewSession: SwimSession {
        var copy = session
        copy.poolLengthMeters = poolLengthMeters
        copy.laps = editableLaps
        copy.notes = notes
        return copy
    }

    private var previewMetrics: SwimSessionMetrics {
        SwimAnalyticsEngine.analyze(session: previewSession)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        livePreviewCard
                        if !session.isOpenWater {
                            quickBulkCard
                        }
                        individualLapsCard
                        effortAndGearCard
                        notesCard

                        if session.hasUserEdits {
                            Button(role: .destructive) {
                                PoolHaptics.notify(.warning)
                                swimRepo.resetOverride(for: session.id, in: modelContext)
                                dismiss()
                            } label: {
                                Text(NSLocalizedString("fixer.reset_original", comment: ""))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(PoolPalette.coralAlert)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(PoolPalette.coralAlert.opacity(0.35), lineWidth: 0.6)
                                    )
                            }
                            .buttonStyle(BouncyButtonStyle(scale: 0.98))
                            .accessibilityIdentifier("lapFixerResetButton")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
            }
            .navigationTitle(NSLocalizedString("fixer.title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("action.cancel", comment: "")) {
                        PoolHaptics.impact(.light)
                        dismiss()
                    }
                    .foregroundStyle(.white.opacity(0.75))
                    .accessibilityIdentifier("lapFixerCancelButton")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("action.save", comment: "")) {
                        PoolHaptics.notify(.success)
                        swimRepo.saveOverride(
                            for: session,
                            poolLengthMeters: poolLengthMeters,
                            laps: editableLaps,
                            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            effortRPE: effortRPE,
                            gearTags: SwimGearTag.allCases.filter { selectedGear.contains($0) },
                            in: modelContext
                        )
                        LapTelemetry.track("lap_fixer_applied", properties: [
                            "has_notes": !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            "has_rpe": effortRPE != nil,
                            "gear_count": selectedGear.count
                        ])
                        LapObservability.log("fixer", level: .info, "Saved lap fixer override")
                        dismiss()
                    }
                    .font(.headline.bold())
                    .foregroundStyle(PoolPalette.aquaGlow)
                    .accessibilityIdentifier("lapFixerSaveButton")
                }
            }
        }
        .trackLapScreenDwell("lap_fixer")
        .preferredColorScheme(.dark)
    }

    // MARK: - Live Recalculated Telemetry Strip

    private var livePreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("fixer.preview_section", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.46))

            HStack(spacing: 0) {
                previewCol(
                    label: NSLocalizedString("metric.distance", comment: ""),
                    value: unit.formatDistance(previewMetrics.totalDistanceMeters),
                    color: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                previewCol(
                    label: NSLocalizedString("metric.active_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(previewMetrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                    color: PoolPalette.aquaGlow
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                previewCol(
                    label: "SWOLF",
                    value: previewMetrics.averageSwolf.map { String(format: "%.0f ↓", $0) } ?? "—",
                    color: PoolPalette.mintLane
                )
            }
        }
        .poolCard()
    }

    private func previewCol(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .contentTransition(.numericText())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Quick Bulk Corrections

    private var quickBulkCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("fixer.pool_section", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.46))

            // Pool Length Segmented Chips
            VStack(alignment: .leading, spacing: 8) {
                Text(NSLocalizedString("manual.pool_length", comment: ""))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))

                HStack(spacing: 6) {
                    poolLenChip("25 m", meters: 25.0)
                    poolLenChip("50 m", meters: 50.0)
                    poolLenChip("25 yd", meters: 22.86)
                    poolLenChip("33.3 m", meters: 33.33)
                }
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            // Bulk Stroke Re-tagger
            HStack(spacing: 10) {
                Text(NSLocalizedString("fixer.bulk_stroke", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Picker("", selection: $bulkStroke) {
                    ForEach(SwimStrokeStyle.allCases) { s in
                        Text(s.localizedTitle).tag(s)
                    }
                }
                .labelsHidden()
                .tint(.white.opacity(0.85))

                Button {
                    PoolHaptics.impact(.medium)
                    for idx in editableLaps.indices where !editableLaps[idx].isRest {
                        editableLaps[idx].strokeStyle = bulkStroke
                        editableLaps[idx].isUserEdited = true
                    }
                } label: {
                    Text(NSLocalizedString("fixer.apply_all", comment: ""))
                        .font(.caption.bold())
                        .foregroundStyle(PoolPalette.abyssalBase)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.94))
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            Button {
                PoolHaptics.impact(.medium, intensity: 0.85)
                withAnimation(PoolMotion.snappy) {
                    addMissedLap()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "plus.circle.fill")
                        .font(.subheadline)
                    Text(NSLocalizedString("fixer.add_missed_lap", comment: ""))
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(PoolPalette.aquaGlow)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                )
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.97))
            .accessibilityIdentifier("lapFixerAddLapButton")
        }
        .poolCard()
    }

    private func poolLenChip(_ title: String, meters: Double) -> some View {
        let isSelected = abs(poolLengthMeters - meters) < 0.3
        return Button {
            PoolHaptics.selection()
            withAnimation(PoolMotion.snappy) {
                poolLengthMeters = meters
                for idx in editableLaps.indices where !editableLaps[idx].isRest {
                    editableLaps[idx].distanceMeters = meters
                    editableLaps[idx].isUserEdited = true
                }
            }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? PoolPalette.abyssalBase : .white.opacity(0.74))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(isSelected ? Color.white : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.95))
    }

    // MARK: - Individual Laps Editor

    private var individualLapsCard: some View {
        let activeIndices = editableLaps.indices.filter { !editableLaps[$0].isRest }
        return VStack(alignment: .leading, spacing: 10) {
            Text(NSLocalizedString("fixer.laps_section", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.46))

            ForEach(Array(activeIndices.enumerated()), id: \.element) { pos, idx in
                let lap = editableLaps[idx]
                HStack(spacing: 10) {
                    Text("#\(lap.index)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(width: 28, alignment: .leading)

                    Circle()
                        .fill(lap.strokeStyle.tintColor)
                        .frame(width: 6, height: 6)

                    Picker("", selection: $editableLaps[idx].strokeStyle) {
                        ForEach(SwimStrokeStyle.allCases) { s in
                            Text(s.localizedTitle).tag(s)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .tint(.white)

                    Spacer()

                    Text(SwimFormatters.formatLapTime(lap.durationSeconds))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))

                    Button(role: .destructive) {
                        PoolHaptics.impact(.light)
                        withAnimation(PoolMotion.snappy) {
                            deleteLap(lap.id)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(PoolPalette.coralAlert.opacity(0.85))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.05), in: Circle())
                    }
                    .buttonStyle(.plain)
                }

                if pos < activeIndices.count - 1 {
                    Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                }
            }
        }
        .poolCard()
    }

    // MARK: - Effort RPE & Gear Tags

    private var effortAndGearCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("rpe.section_title", comment: ""))
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.46))
                Spacer()
                if let r = effortRPE, let lvl = SwimEffortLevel(rawValue: r) {
                    Text(lvl.localizedTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }

            HStack(spacing: 7) {
                ForEach(SwimEffortLevel.allCases) { lvl in
                    let active = effortRPE == lvl.rawValue
                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            effortRPE = active ? nil : lvl.rawValue
                        }
                    } label: {
                        Text("\(lvl.rawValue)")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(active ? PoolPalette.abyssalBase : .white.opacity(0.74))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(active ? Color.white : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.94))
                }
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(SwimGearTag.allCases) { gear in
                    let active = selectedGear.contains(gear)
                    Button {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            if active { selectedGear.remove(gear) } else { selectedGear.insert(gear) }
                        }
                    } label: {
                        Text(gear.localizedTitle)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(active ? PoolPalette.abyssalBase : .white.opacity(0.72))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(active ? Color.white : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.95))
                }
            }
        }
        .poolCard()
    }

    // MARK: - Notes Card

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(NSLocalizedString("fixer.notes_section", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.46))

            TextField(NSLocalizedString("manual.notes_placeholder", comment: ""), text: $notes, axis: .vertical)
                .lineLimit(2...4)
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(12)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .poolCard()
    }

    private func addMissedLap() {
        let active = editableLaps.filter { !$0.isRest }
        let avgDur = active.isEmpty ? 30.0 : active.reduce(0) { $0 + $1.durationSeconds } / Double(active.count)
        let strokeVals = active.compactMap(\.strokeCount)
        let avgStrokes = strokeVals.isEmpty ? nil : strokeVals.reduce(0, +) / strokeVals.count
        let style = active.last?.strokeStyle ?? .freestyle
        let newIndex = (editableLaps.map(\.index).max() ?? 0) + 1
        editableLaps.append(SwimLap(
            index: newIndex,
            distanceMeters: poolLengthMeters,
            durationSeconds: avgDur,
            strokeCount: avgStrokes,
            strokeStyle: style,
            averageHeartRate: session.averageHeartRate,
            isRest: false,
            isUserEdited: true
        ))
    }

    private func deleteLap(_ id: UUID) {
        editableLaps.removeAll { $0.id == id }
        var counter = 1
        for i in editableLaps.indices where !editableLaps[i].isRest {
            editableLaps[i].index = counter
            counter += 1
        }
    }
}
