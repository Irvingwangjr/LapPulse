import SwiftData
import SwiftUI

/// 1-Tap Non-Destructive Post-Swim Lap, Stroke & Pool-Length Fixer (solves #1 Apple Watch swimming complaint!).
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
            Form {
                Section(NSLocalizedString("fixer.preview_section", comment: "")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(NSLocalizedString("metric.distance", comment: ""))
                                .font(.caption2).foregroundStyle(.secondary)
                            Text(unit.formatDistance(previewMetrics.totalDistanceMeters))
                                .font(.headline.bold().monospacedDigit())
                                .foregroundStyle(PoolPalette.poolBlue)
                        }
                        Spacer()
                        VStack(alignment: .center, spacing: 2) {
                            Text(NSLocalizedString("metric.active_pace", comment: ""))
                                .font(.caption2).foregroundStyle(.secondary)
                            Text("\(SwimFormatters.formatPace(previewMetrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)")
                                .font(.headline.bold().monospacedDigit())
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("SWOLF")
                                .font(.caption2).foregroundStyle(.secondary)
                            Text(previewMetrics.averageSwolf.map { String(format: "%.0f", $0) } ?? "—")
                                .font(.headline.bold().monospacedDigit())
                                .foregroundStyle(PoolPalette.mintLane)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if !session.isOpenWater {
                    Section(NSLocalizedString("fixer.pool_section", comment: "")) {
                        Picker(NSLocalizedString("manual.pool_length", comment: ""), selection: $poolLengthMeters) {
                            Text("25 m").tag(25.0)
                            Text("50 m").tag(50.0)
                            Text("25 yd").tag(22.86)
                            Text("33.3 m").tag(33.33)
                        }
                        .onChange(of: poolLengthMeters) { _, newLength in
                            PoolHaptics.selection()
                            for idx in editableLaps.indices where !editableLaps[idx].isRest {
                                editableLaps[idx].distanceMeters = newLength
                                editableLaps[idx].isUserEdited = true
                            }
                        }

                        HStack {
                            Picker(NSLocalizedString("fixer.bulk_stroke", comment: ""), selection: $bulkStroke) {
                                ForEach(SwimStrokeStyle.allCases) { s in
                                    Text(s.localizedTitle).tag(s)
                                }
                            }
                            Button(NSLocalizedString("fixer.apply_all", comment: "")) {
                                PoolHaptics.impact(.medium)
                                for idx in editableLaps.indices where !editableLaps[idx].isRest {
                                    editableLaps[idx].strokeStyle = bulkStroke
                                    editableLaps[idx].isUserEdited = true
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Button {
                            PoolHaptics.impact(.medium, intensity: 0.85)
                            addMissedLap()
                        } label: {
                            Label(NSLocalizedString("fixer.add_missed_lap", comment: ""), systemImage: "plus.circle.fill")
                                .foregroundStyle(PoolPalette.aquaGlow)
                        }
                    }
                }

                Section(NSLocalizedString("fixer.laps_section", comment: "")) {
                    ForEach($editableLaps) { $lap in
                        if !lap.isRest {
                            HStack(spacing: 10) {
                                Text("#\(lap.index)")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 28, alignment: .leading)

                                Picker("", selection: $lap.strokeStyle) {
                                    ForEach(SwimStrokeStyle.allCases) { s in
                                        Text(s.localizedTitle).tag(s)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)

                                Spacer()

                                Text(SwimFormatters.formatLapTime(lap.durationSeconds))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)

                                Button(role: .destructive) {
                                    deleteLap(lap.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                Section(NSLocalizedString("rpe.section_title", comment: "")) {
                    Picker(NSLocalizedString("rpe.section_title", comment: ""), selection: $effortRPE) {
                        Text("—").tag(Int?.none)
                        ForEach(SwimEffortLevel.allCases) { lvl in
                            Text("\(lvl.rawValue) · \(lvl.localizedTitle)").tag(Optional(lvl.rawValue))
                        }
                    }
                    .onChange(of: effortRPE) { _, _ in PoolHaptics.selection() }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(SwimGearTag.allCases) { gear in
                            let active = selectedGear.contains(gear)
                            Button {
                                PoolHaptics.selection()
                                if active { selectedGear.remove(gear) } else { selectedGear.insert(gear) }
                            } label: {
                                Text(gear.localizedTitle)
                                    .font(.caption2.bold())
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(active ? PoolPalette.aquaGlow.opacity(0.28) : Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(active ? PoolPalette.aquaGlow : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(NSLocalizedString("fixer.notes_section", comment: "")) {
                    TextField(NSLocalizedString("manual.notes_placeholder", comment: ""), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                if session.hasUserEdits {
                    Section {
                        Button(role: .destructive) {
                            PoolHaptics.notify(.warning)
                            swimRepo.resetOverride(for: session.id, in: modelContext)
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Text(NSLocalizedString("fixer.reset_original", comment: ""))
                                Spacer()
                            }
                        }
                    }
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
                        dismiss()
                    }
                }
            }
        }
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
