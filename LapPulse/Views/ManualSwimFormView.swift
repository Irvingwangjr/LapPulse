import SwiftData
import SwiftUI

struct ManualSwimFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let unit: SwimUnitSystem

    @State private var date: Date = Date()
    @State private var distanceText: String = "1000"
    @State private var activeMinutes: Int = 22
    @State private var activeSeconds: Int = 30
    @State private var restMinutes: Int = 2
    @State private var poolLengthMeters: Double = 25
    @State private var isOpenWater: Bool = false
    @State private var strokeStyle: SwimStrokeStyle = .freestyle
    @State private var strokesPerLapText: String = "14"
    @State private var avgHRText: String = ""
    @State private var notes: String = ""

    private var isValid: Bool {
        (Double(distanceText) ?? 0) > 0 && (activeMinutes * 60 + activeSeconds) > 10
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(NSLocalizedString("manual.section_core", comment: "")) {
                    DatePicker(NSLocalizedString("manual.date", comment: ""), selection: $date)

                    HStack {
                        Text(NSLocalizedString("metric.distance", comment: ""))
                        Spacer()
                        TextField("1000", text: $distanceText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                        Text(unit.shortUnit)
                            .foregroundStyle(.secondary)
                    }

                    Toggle(NSLocalizedString("pool.open_water", comment: ""), isOn: $isOpenWater)

                    if !isOpenWater {
                        Picker(NSLocalizedString("manual.pool_length", comment: ""), selection: $poolLengthMeters) {
                            Text("25 m").tag(25.0)
                            Text("50 m").tag(50.0)
                            Text("25 yd").tag(22.86)
                            Text("33.3 m").tag(33.33)
                        }
                    }

                    Picker(NSLocalizedString("manual.stroke", comment: ""), selection: $strokeStyle) {
                        ForEach(SwimStrokeStyle.allCases) { style in
                            Text(style.localizedTitle).tag(style)
                        }
                    }
                }

                Section(NSLocalizedString("manual.section_time", comment: "")) {
                    Stepper(
                        String(format: NSLocalizedString("manual.active_min", comment: ""), activeMinutes),
                        value: $activeMinutes,
                        in: 0...240
                    )
                    Stepper(
                        String(format: NSLocalizedString("manual.active_sec", comment: ""), activeSeconds),
                        value: $activeSeconds,
                        in: 0...55,
                        step: 5
                    )
                    Stepper(
                        String(format: NSLocalizedString("manual.rest_min", comment: ""), restMinutes),
                        value: $restMinutes,
                        in: 0...60
                    )
                }

                Section(NSLocalizedString("manual.section_optional", comment: "")) {
                    HStack {
                        Text(NSLocalizedString("manual.strokes_per_lap", comment: ""))
                        Spacer()
                        TextField("14", text: $strokesPerLapText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                    }
                    HStack {
                        Text(NSLocalizedString("manual.avg_hr", comment: ""))
                        Spacer()
                        TextField("145", text: $avgHRText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                        Text("bpm").foregroundStyle(.secondary)
                    }
                    TextField(NSLocalizedString("manual.notes_placeholder", comment: ""), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(NSLocalizedString("manual.title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("action.cancel", comment: "")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("action.save", comment: "")) { save() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private func save() {
        let displayDist = Double(distanceText) ?? 1000
        let distMeters = unit.metersFromDisplay(displayDist)
        let activeSec = Double(activeMinutes * 60 + activeSeconds)
        let restSec = Double(restMinutes * 60)
        let strokes = Int(strokesPerLapText)
        let hr = Double(avgHRText)

        let record = ManualSwimRecord(
            startDate: date,
            distanceMeters: distMeters,
            activeDurationSeconds: activeSec,
            restDurationSeconds: restSec,
            poolLengthMeters: isOpenWater ? 0 : poolLengthMeters,
            strokeStyle: strokeStyle,
            averageStrokesPerLap: (strokes ?? 0) > 0 ? strokes : nil,
            averageHeartRate: (hr ?? 0) > 40 ? hr : nil,
            isOpenWater: isOpenWater,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        modelContext.insert(record)
        try? modelContext.save()
        PoolHaptics.notify(.success)
        dismiss()
    }
}
