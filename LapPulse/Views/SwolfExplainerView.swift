import SwiftUI

// MARK: - Plain-Language SWOLF Clarity Helper

struct SwolfSummary {
    let rawValue: Int
    let normalized25m: Double
    let gradeLabel: String
    let tintColor: Color
    /// 0.0 (left, fastest/lowest) ... 1.0 (right, beginner/higher)
    let gaugeFraction: Double

    static func evaluate(swolf: Double, poolLengthMeters: Double = 25.0) -> SwolfSummary {
        let rounded = Int(swolf.rounded())
        let norm25 = poolLengthMeters >= 45 ? swolf * 0.52 : swolf
        let grade: String
        let color: Color
        switch norm25 {
        case ..<32:
            grade = NSLocalizedString("swolf.grade_elite", comment: "")
            color = PoolPalette.aquaGlow
        case 32..<40:
            grade = NSLocalizedString("swolf.grade_smooth", comment: "")
            color = PoolPalette.mintLane
        case 40..<48:
            grade = NSLocalizedString("swolf.grade_steady", comment: "")
            color = .white
        default:
            grade = NSLocalizedString("swolf.grade_building", comment: "")
            color = PoolPalette.goldPR
        }
        let clamped = min(62.0, max(24.0, norm25))
        let fraction = (clamped - 24.0) / (62.0 - 24.0)
        return SwolfSummary(
            rawValue: rounded,
            normalized25m: norm25,
            gradeLabel: grade,
            tintColor: color,
            gaugeFraction: fraction
        )
    }
}

// MARK: - Reusable Precision SWOLF Spectrum Gauge (Lower on Left = Better!)

struct SwolfVisualGauge: View {
    let swolfValue: Double?
    var poolLengthMeters: Double = 25.0

    var body: some View {
        let summary = swolfValue.map { SwolfSummary.evaluate(swolf: $0, poolLengthMeters: poolLengthMeters) }

        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(NSLocalizedString("swolf.lower_is_better", comment: ""))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                if let summary {
                    Text("SWOLF \(summary.rawValue) · \(summary.gradeLabel)")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(summary.tintColor)
                }
            }

            GeometryReader { geo in
                let w = max(1, geo.size.width)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    PoolPalette.aquaGlow,
                                    PoolPalette.mintLane,
                                    Color.white.opacity(0.55),
                                    PoolPalette.goldPR
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 5)
                        .opacity(0.85)

                    if let summary {
                        let markerX = min(w - 12, max(0, w * summary.gaugeFraction - 6))
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(PoolPalette.abyssalBase, lineWidth: 2))
                            .offset(x: markerX)
                    }
                }
            }
            .frame(height: 12)

            HStack {
                Text(NSLocalizedString(poolLengthMeters >= 45 ? "swolf.scale_fast_50" : "swolf.scale_fast", comment: ""))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.52))
                Spacer()
                Text(NSLocalizedString(poolLengthMeters >= 45 ? "swolf.scale_starter_50" : "swolf.scale_starter", comment: ""))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.40))
            }
        }
    }
}

// MARK: - 3-Second Visual SWOLF Explainer Sheet (Flat Editorial Hierarchy)

struct SwolfExplainerSheet: View {
    @Environment(\.dismiss) private var dismiss

    var highlightSwolf: Double? = nil
    var poolLengthMeters: Double = 25.0

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("swolf.lower_is_better", comment: ""))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PoolPalette.mintLane)

                            Text(NSLocalizedString("swolf.explain_headline", comment: ""))
                                .font(.title2.bold())
                                .foregroundStyle(.white)

                            Text(NSLocalizedString("swolf.explain_body", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.64))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        let isLongCourse = poolLengthMeters >= 45
                        // Flat Architectural Formula Strip (ZERO Nested Colored Boxes)
                        VStack(alignment: .leading, spacing: 14) {
                            Text(NSLocalizedString(isLongCourse ? "swolf.example_title_50" : "swolf.example_title", comment: ""))
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(1.0)
                                .foregroundStyle(.white.opacity(0.46))
                                .textCase(.uppercase)

                            HStack(spacing: 0) {
                                formulaColumn(
                                    value: isLongCourse ? "52s" : "25s",
                                    label: NSLocalizedString("swolf.box_time", comment: ""),
                                    color: .white
                                )
                                Text("+")
                                    .font(.title3.weight(.light))
                                    .foregroundStyle(.white.opacity(0.35))
                                    .frame(width: 24)
                                formulaColumn(
                                    value: isLongCourse ? "28" : "15",
                                    label: NSLocalizedString("swolf.box_strokes", comment: ""),
                                    color: PoolPalette.aquaGlow
                                )
                                Text("=")
                                    .font(.title3.weight(.light))
                                    .foregroundStyle(.white.opacity(0.35))
                                    .frame(width: 24)
                                formulaColumn(
                                    value: isLongCourse ? "80" : "40",
                                    label: "SWOLF",
                                    color: PoolPalette.mintLane
                                )
                            }
                        }
                        .poolCard()

                        // Live Visual Spectrum Gauge + Pool-Length-Aware Tier Table
                        VStack(alignment: .leading, spacing: 14) {
                            Text(NSLocalizedString(isLongCourse ? "swolf.tiers_title_50" : "swolf.tiers_title", comment: ""))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)

                            SwolfVisualGauge(
                                swolfValue: highlightSwolf ?? (isLongCourse ? 80 : 40),
                                poolLengthMeters: poolLengthMeters
                            )

                            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

                            VStack(spacing: 9) {
                                tierRow(range: isLongCourse ? "< 58" : "< 30", title: NSLocalizedString("swolf.grade_elite", comment: ""), color: PoolPalette.aquaGlow)
                                tierRow(range: isLongCourse ? "58 – 72" : "30 – 37", title: NSLocalizedString("swolf.grade_smooth", comment: ""), color: PoolPalette.mintLane)
                                tierRow(range: isLongCourse ? "73 – 88" : "38 – 45", title: NSLocalizedString("swolf.grade_steady", comment: ""), color: .white)
                                tierRow(range: isLongCourse ? "95+" : "50+", title: NSLocalizedString("swolf.grade_building", comment: ""), color: PoolPalette.goldPR)
                            }
                        }
                        .poolCard()

                        // Apple Watch Baseline Tip
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "applewatch")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))
                                .padding(.top, 1)
                            Text(NSLocalizedString("swolf.explain_apple_watch", comment: ""))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .poolCard()
                    }
                    .padding(18)
                }
            }
            .navigationTitle(NSLocalizedString("swolf.explain_title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("action.done", comment: "")) {
                        PoolHaptics.impact(.light)
                        dismiss()
                    }
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("swolfDoneButton")
                }
            }
        }
        .preferredColorScheme(.dark)
        .trackLapScreenDwell("swolf_explainer")
        .presentationDetents([.large])
    }

    private func formulaColumn(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
    }

    private func tierRow(range: String, title: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(range)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 64, alignment: .leading)
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.68))
            Spacer()
        }
    }
}
