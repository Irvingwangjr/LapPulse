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
            color = PoolPalette.poolBlue
        default:
            grade = NSLocalizedString("swolf.grade_building", comment: "")
            color = PoolPalette.goldPR
        }
        // Map norm25 in [24 ... 62] -> [0.04 ... 0.96]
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

// MARK: - Reusable Compact Visual SWOLF Spectrum Gauge (Lower on Left = Better!)

struct SwolfVisualGauge: View {
    let swolfValue: Double?
    var poolLengthMeters: Double = 25.0

    var body: some View {
        let summary = swolfValue.map { SwolfSummary.evaluate(swolf: $0, poolLengthMeters: poolLengthMeters) }

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(NSLocalizedString("swolf.lower_is_better", comment: ""))
                    .font(.caption2.bold())
                    .foregroundStyle(PoolPalette.aquaGlow)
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
                                    PoolPalette.poolBlue,
                                    PoolPalette.goldPR
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 8)
                        .opacity(0.88)

                    if let summary {
                        let markerX = min(w - 14, max(0, w * summary.gaugeFraction - 7))
                        Circle()
                            .fill(Color.white)
                            .frame(width: 14, height: 14)
                            .overlay(Circle().strokeBorder(summary.tintColor, lineWidth: 2.5))
                            .shadow(color: summary.tintColor.opacity(0.8), radius: 6)
                            .offset(x: markerX)
                    }
                }
            }
            .frame(height: 14)

            HStack {
                Text(NSLocalizedString("swolf.scale_fast", comment: ""))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PoolPalette.aquaGlow.opacity(0.9))
                Spacer()
                Text(NSLocalizedString("swolf.scale_starter", comment: ""))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }
}

// MARK: - 3-Second Visual SWOLF Explainer Sheet

struct SwolfExplainerSheet: View {
    @Environment(\.dismiss) private var dismiss

    var highlightSwolf: Double? = nil
    var poolLengthMeters: Double = 25.0

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop(accent: PoolPalette.aquaGlow, secondaryAccent: PoolPalette.mintLane)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Hero badge: Swim + Golf = Lower is Better!
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.circle.fill")
                                    .foregroundStyle(PoolPalette.mintLane)
                                Text(NSLocalizedString("swolf.lower_is_better", comment: ""))
                                    .font(.caption.bold())
                                    .foregroundStyle(PoolPalette.mintLane)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(PoolPalette.mintLane.opacity(0.16), in: Capsule())

                            Text(NSLocalizedString("swolf.explain_headline", comment: ""))
                                .font(.title2.bold())
                                .foregroundStyle(.white)

                            Text(NSLocalizedString("swolf.explain_body", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.76))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // 3-Box Visual Equation Card: 25s + 15 strokes = 40 SWOLF
                        VStack(alignment: .leading, spacing: 12) {
                            Text(NSLocalizedString("swolf.example_title", comment: ""))
                                .font(.caption.bold())
                                .foregroundStyle(.white.opacity(0.62))
                                .textCase(.uppercase)

                            HStack(spacing: 8) {
                                formulaBox(
                                    value: "25s",
                                    label: NSLocalizedString("swolf.box_time", comment: ""),
                                    color: PoolPalette.poolBlue
                                )
                                Text("+")
                                    .font(.title3.bold())
                                    .foregroundStyle(.white.opacity(0.55))
                                formulaBox(
                                    value: "15",
                                    label: NSLocalizedString("swolf.box_strokes", comment: ""),
                                    color: PoolPalette.aquaGlow
                                )
                                Text("=")
                                    .font(.title3.bold())
                                    .foregroundStyle(.white.opacity(0.55))
                                formulaBox(
                                    value: "40",
                                    label: "SWOLF",
                                    color: PoolPalette.mintLane
                                )
                            }
                        }
                        .poolCard(cornerRadius: 22, padding: 16)

                        // Live Visual Spectrum Gauge + 25m Tier Table
                        VStack(alignment: .leading, spacing: 14) {
                            Text(NSLocalizedString("swolf.tiers_title", comment: ""))
                                .font(.headline.bold())
                                .foregroundStyle(.white)

                            SwolfVisualGauge(
                                swolfValue: highlightSwolf ?? 40,
                                poolLengthMeters: poolLengthMeters
                            )

                            VStack(spacing: 8) {
                                tierRow(range: "< 30", title: NSLocalizedString("swolf.grade_elite", comment: ""), color: PoolPalette.aquaGlow)
                                tierRow(range: "30 – 37", title: NSLocalizedString("swolf.grade_smooth", comment: ""), color: PoolPalette.mintLane)
                                tierRow(range: "38 – 45", title: NSLocalizedString("swolf.grade_steady", comment: ""), color: PoolPalette.poolBlue)
                                tierRow(range: "50+", title: NSLocalizedString("swolf.grade_building", comment: ""), color: PoolPalette.goldPR)
                            }
                        }
                        .poolCard(cornerRadius: 22, padding: 16)

                        // Apple Watch Baseline Tip
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "applewatch")
                                .font(.title3)
                                .foregroundStyle(PoolPalette.aquaGlow)
                            Text(NSLocalizedString("swolf.explain_apple_watch", comment: ""))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.76))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(PoolPalette.aquaGlow.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
    }

    private func formulaBox(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(color.opacity(0.28), lineWidth: 0.8)
        )
    }

    private func tierRow(range: String, title: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(range)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 64, alignment: .leading)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.76))
            Spacer()
        }
    }
}
