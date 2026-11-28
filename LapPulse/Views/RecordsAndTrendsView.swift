import Charts
import SwiftUI

struct RecordsAndTrendsView: View {
    @Environment(StoreManager.self) private var storeManager

    let sessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let onShowPaywall: () -> Void

    @State private var css400Min: Int = 7
    @State private var css400Sec: Int = 30
    @State private var css200Min: Int = 3
    @State private var css200Sec: Int = 35
    @State private var trendStrokeFilter: SwimStrokeStyle?

    private var cssResult: CSSResult? {
        SwimAnalyticsEngine.computeCSS(
            time400Seconds: Double(css400Min * 60 + css400Sec),
            time200Seconds: Double(css200Min * 60 + css200Sec)
        )
    }

    private var swolfTrendPoints: [(date: Date, swolf: Double)] {
        sessions.reversed().compactMap { s in
            let m = SwimAnalyticsEngine.analyze(session: s)
            if let filter = trendStrokeFilter, m.primaryStroke != filter {
                return nil
            }
            guard let sw = m.averageSwolf else { return nil }
            return (s.startDate, sw)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        prMedalWallCard
                        englishChannelMilestoneCard
                        swolfTrendCard
                        cssCalculatorCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle(NSLocalizedString("tab.records", comment: ""))
        }
    }

    private var prMedalWallCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(NSLocalizedString("pr.wall_title", comment: ""), systemImage: "trophy.fill")
                    .font(.headline.bold())
                    .foregroundStyle(PoolPalette.goldPR)
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                prTile(
                    icon: "bolt.fill",
                    tint: PoolPalette.poolBlue,
                    title: NSLocalizedString("pr.fastest_100", comment: ""),
                    value: "\(SwimFormatters.formatPace(records.fastest100PaceSeconds))\(unit.paceUnitLabel)"
                )
                prTile(
                    icon: "gauge.with.needle.fill",
                    tint: PoolPalette.mintLane,
                    title: NSLocalizedString("pr.best_swolf", comment: ""),
                    value: records.bestSwolfOverall.map { "\($0)" } ?? "—"
                )
                prTile(
                    icon: "ruler.fill",
                    tint: PoolPalette.aquaGlow,
                    title: NSLocalizedString("pr.longest_swim", comment: ""),
                    value: records.longestSwimMeters.map { unit.formatDistance($0) } ?? "—"
                )
                prTile(
                    icon: "stopwatch.fill",
                    tint: PoolPalette.goldPR,
                    title: NSLocalizedString("pr.fastest_lap", comment: ""),
                    value: records.fastestLapSeconds.map { SwimFormatters.formatLapTime($0) } ?? "—"
                )
            }

            if !records.bestSwolfByStroke.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SwimStrokeStyle.allCases) { style in
                            if let sw = records.bestSwolfByStroke[style] {
                                HStack(spacing: 5) {
                                    Circle().fill(style.tintColor).frame(width: 7, height: 7)
                                    Text("\(style.localizedTitle) SWOLF \(sw)")
                                        .font(.caption2.bold().monospacedDigit())
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(style.tintColor.opacity(0.12), in: Capsule())
                            }
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private func prTile(icon: String, tint: Color, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.bold())
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var englishChannelMilestoneCard: some View {
        let pct = min(1.0, records.englishChannelPercent / 100.0)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(NSLocalizedString("pr.landmark_title", comment: ""), systemImage: "water.waves")
                    .font(.headline.bold())
                Spacer()
                Text(String(format: "%.1f%%", records.englishChannelPercent))
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.poolBlue)
            }

            Text(String(
                format: NSLocalizedString("pr.landmark_desc", comment: ""),
                unit.formatDistance(records.yearlyDistanceMeters),
                records.olympicPoolLengthsYearly
            ))
            .font(.caption)
            .foregroundStyle(.secondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow, PoolPalette.mintLane],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, geo.size.width * pct))
                }
            }
            .frame(height: 10)
        }
        .poolCard()
    }

    private var swolfTrendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(NSLocalizedString("trends.swolf_title", comment: ""))
                    .font(.headline.bold())
                Spacer()
                if !storeManager.isPro {
                    Button(action: onShowPaywall) {
                        Label("Pro", systemImage: "lock.fill")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(PoolPalette.poolBlue.opacity(0.14), in: Capsule())
                    }
                }
            }

            if swolfTrendPoints.count < 2 {
                Text(NSLocalizedString("trends.need_more_swims", comment: ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
            } else {
                ZStack {
                    Chart(Array(swolfTrendPoints.enumerated()), id: \.offset) { _, pt in
                        LineMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(PoolPalette.mintLane)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        PointMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(PoolPalette.poolBlue)
                    }
                    .frame(height: 165)
                    .blur(radius: storeManager.isPro ? 0 : 4)

                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            Label(NSLocalizedString("trends.unlock_pro", comment: ""), systemImage: "crown.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(PoolPalette.poolBlue, in: Capsule())
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private var cssCalculatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(NSLocalizedString("css.title", comment: ""), systemImage: "gauge.with.needle.fill")
                .font(.headline.bold())

            Text(NSLocalizedString("css.subtitle", comment: ""))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("400\(unit.shortUnit)")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        Picker("", selection: $css400Min) {
                            ForEach(4...15, id: \.self) { Text("\($0)m").tag($0) }
                        }
                        .labelsHidden()
                        Picker("", selection: $css400Sec) {
                            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text(String(format: "%02ds", $0)).tag($0) }
                        }
                        .labelsHidden()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("200\(unit.shortUnit)")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        Picker("", selection: $css200Min) {
                            ForEach(1...8, id: \.self) { Text("\($0)m").tag($0) }
                        }
                        .labelsHidden()
                        Picker("", selection: $css200Sec) {
                            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text(String(format: "%02ds", $0)).tag($0) }
                        }
                        .labelsHidden()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let css = cssResult {
                VStack(spacing: 8) {
                    HStack {
                        Text(NSLocalizedString("css.threshold_label", comment: ""))
                            .font(.subheadline.bold())
                        Spacer()
                        Text("\(SwimFormatters.formatPace(css.cssPacePer100Seconds))\(unit.paceUnitLabel)")
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(PoolPalette.poolBlue)
                    }
                    Divider().opacity(0.5)
                    cssZoneRow(
                        label: NSLocalizedString("css.zone_easy", comment: ""),
                        range: "\(SwimFormatters.formatPace(css.easyMinPace)) – \(SwimFormatters.formatPace(css.easyMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.mintLane
                    )
                    cssZoneRow(
                        label: NSLocalizedString("css.zone_threshold", comment: ""),
                        range: "\(SwimFormatters.formatPace(css.thresholdMinPace)) – \(SwimFormatters.formatPace(css.thresholdMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.poolBlue
                    )
                    cssZoneRow(
                        label: NSLocalizedString("css.zone_sprint", comment: ""),
                        range: "< \(SwimFormatters.formatPace(css.sprintMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.goldPR
                    )
                }
                .padding(12)
                .background(PoolPalette.poolBlue.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .poolCard()
    }

    private func cssZoneRow(label: String, range: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(.caption.weight(.medium))
            Spacer()
            Text(range).font(.caption.bold().monospacedDigit())
        }
    }
}
