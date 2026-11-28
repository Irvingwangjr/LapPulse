import Charts
import SwiftUI

struct RecordsAndTrendsView: View {
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimmerProfileStore.self) private var profileStore

    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let onShowPaywall: () -> Void

    @State private var css400Min: Int = 7
    @State private var css400Sec: Int = 30
    @State private var css200Min: Int = 3
    @State private var css200Sec: Int = 35
    @State private var trendStrokeFilter: SwimStrokeStyle?
    @State private var showingSwolfExplainer = false

    private var cssResult: CSSResult? {
        SwimAnalyticsEngine.computeCSS(
            time400Seconds: Double(css400Min * 60 + css400Sec),
            time200Seconds: Double(css200Min * 60 + css200Sec)
        )
    }

    private var swolfTrendPoints: [(date: Date, swolf: Double)] {
        sessions.reversed().compactMap { s in
            let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s)
            if let filter = trendStrokeFilter, m.primaryStroke != filter {
                return nil
            }
            guard let sw = m.averageSwolf else { return nil }
            return (s.startDate, sw)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    headerBar
                    prMedalWallCard.poolScrollMotion()
                    englishChannelMilestoneCard.poolScrollMotion()
                    swolfTrendCard.poolScrollMotion()
                    cssCalculatorCard.poolScrollMotion()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 104)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingSwolfExplainer) {
                SwolfExplainerSheet(
                    highlightSwolf: records.bestSwolfOverall.map { Double($0) },
                    poolLengthMeters: profileStore.poolLengthMeters
                )
            }
        }
        .background(Color.clear)
    }

    private var headerBar: some View {
        HStack {
            Text(NSLocalizedString("tab.records", comment: ""))
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            Button {
                PoolHaptics.impact(.light)
                showingSwolfExplainer = true
            } label: {
                HStack(spacing: 4) {
                    Text("SWOLF \(profileStore.targetSwolfLabel) ↓")
                    Image(systemName: "questionmark.circle.fill")
                        .font(.caption2)
                }
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(PoolPalette.mintLane)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PoolPalette.mintLane.opacity(0.16), in: Capsule())
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.94))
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
                Button {
                    PoolHaptics.impact(.light)
                    showingSwolfExplainer = true
                } label: {
                    let swDesc: String = {
                        guard let best = records.bestSwolfOverall else { return "—" }
                        let info = SwolfSummary.evaluate(swolf: Double(best), poolLengthMeters: profileStore.poolLengthMeters)
                        return "\(best) ↓ · \(info.gradeLabel)"
                    }()
                    prTile(
                        icon: "gauge.with.needle.fill",
                        tint: PoolPalette.mintLane,
                        title: NSLocalizedString("swolf.best_tile_title", comment: ""),
                        value: swDesc
                    )
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.96))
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
                                        .foregroundStyle(.white)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(style.tintColor.opacity(0.18), in: Capsule())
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
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
            }
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 0.8)
        )
    }

    private var englishChannelMilestoneCard: some View {
        let pct = min(1.0, records.englishChannelPercent / 100.0)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(NSLocalizedString("pr.landmark_title", comment: ""), systemImage: "water.waves")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.1f%%", records.englishChannelPercent))
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.aquaGlow)
            }

            Text(String(
                format: NSLocalizedString("pr.landmark_desc", comment: ""),
                unit.formatDistance(records.yearlyDistanceMeters),
                records.olympicPoolLengthsYearly
            ))
            .font(.caption)
            .foregroundStyle(.white.opacity(0.65))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.10))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow, PoolPalette.mintLane],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(10, geo.size.width * pct))
                        .shadow(color: PoolPalette.aquaGlow.opacity(0.5), radius: 8)
                }
            }
            .frame(height: 11)
        }
        .poolCard()
    }

    private var swolfTrendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(NSLocalizedString("trends.swolf_title", comment: ""))
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                Button {
                    PoolHaptics.impact(.light)
                    showingSwolfExplainer = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(PoolPalette.aquaGlow)
                }
                .buttonStyle(.plain)
                Spacer()
                if !storeManager.isPro {
                    Button(action: onShowPaywall) {
                        Label("PRO", systemImage: "lock.fill")
                            .font(.caption2.bold())
                            .foregroundStyle(PoolPalette.aquaGlow)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(PoolPalette.poolBlue.opacity(0.22), in: Capsule())
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.94))
                }
            }

            if let bestSwolf = records.bestSwolfOverall {
                SwolfVisualGauge(
                    swolfValue: Double(bestSwolf),
                    poolLengthMeters: profileStore.poolLengthMeters
                )
            }

            if swolfTrendPoints.count < 2 {
                Text(NSLocalizedString("trends.need_more_swims", comment: ""))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
                    .padding(.vertical, 16)
            } else {
                ZStack {
                    Chart(Array(swolfTrendPoints.enumerated()), id: \.offset) { _, pt in
                        AreaMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PoolPalette.mintLane.opacity(0.32), PoolPalette.mintLane.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(PoolPalette.mintLane)
                        .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round))
                        PointMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(PoolPalette.aquaGlow)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                                .foregroundStyle(Color.white.opacity(0.12))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.55))
                        }
                    }
                    .chartXAxis {
                        AxisMarks {
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.55))
                        }
                    }
                    .frame(height: 170)
                    .blur(radius: storeManager.isPro ? 0 : 4)

                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            Label(NSLocalizedString("trends.unlock_pro", comment: ""), systemImage: "crown.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(Color(poolHex: "#040C18"))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(
                                    LinearGradient(
                                        colors: [PoolPalette.aquaGlow, Color(poolHex: "#38BDF8")],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    in: Capsule()
                                )
                                .shadow(color: PoolPalette.aquaGlow.opacity(0.45), radius: 12, y: 4)
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.95))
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
                .foregroundStyle(.white)

            Text(NSLocalizedString("css.subtitle", comment: ""))
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("400\(unit.shortUnit)")
                        .font(.caption.bold())
                        .foregroundStyle(PoolPalette.aquaGlow)
                    HStack(spacing: 4) {
                        Picker("", selection: $css400Min) {
                            ForEach(4...15, id: \.self) { Text("\($0)m").tag($0) }
                        }
                        .labelsHidden()
                        .tint(.white)
                        .onChange(of: css400Min) { _, _ in PoolHaptics.selection() }

                        Picker("", selection: $css400Sec) {
                            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text(String(format: "%02ds", $0)).tag($0) }
                        }
                        .labelsHidden()
                        .tint(.white)
                        .onChange(of: css400Sec) { _, _ in PoolHaptics.selection() }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("200\(unit.shortUnit)")
                        .font(.caption.bold())
                        .foregroundStyle(PoolPalette.aquaGlow)
                    HStack(spacing: 4) {
                        Picker("", selection: $css200Min) {
                            ForEach(1...8, id: \.self) { Text("\($0)m").tag($0) }
                        }
                        .labelsHidden()
                        .tint(.white)
                        .onChange(of: css200Min) { _, _ in PoolHaptics.selection() }

                        Picker("", selection: $css200Sec) {
                            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text(String(format: "%02ds", $0)).tag($0) }
                        }
                        .labelsHidden()
                        .tint(.white)
                        .onChange(of: css200Sec) { _, _ in PoolHaptics.selection() }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            if let css = cssResult {
                VStack(spacing: 9) {
                    HStack {
                        Text(NSLocalizedString("css.threshold_label", comment: ""))
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(SwimFormatters.formatPace(css.cssPacePer100Seconds))\(unit.paceUnitLabel)")
                            .font(.title3.bold().monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                    Divider().overlay(Color.white.opacity(0.12))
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
                .padding(14)
                .background(PoolPalette.poolBlue.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(PoolPalette.aquaGlow.opacity(0.24), lineWidth: 0.8)
                )
            }
        }
        .poolCard()
    }

    private func cssZoneRow(label: String, range: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.84))
            Spacer()
            Text(range).font(.caption.bold().monospacedDigit()).foregroundStyle(.white)
        }
    }
}
