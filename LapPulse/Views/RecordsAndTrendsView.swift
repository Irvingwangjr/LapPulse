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

    private var bestSwolfPoolLength: Double {
        records.lapRecordsPoolLengthMeters ?? records.bestSwolfPoolLengthMeters ?? profileStore.poolLengthMeters
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    headerBar
                    prMedalWallCard
                    englishChannelMilestoneCard
                    swolfTrendCard
                    cssCalculatorCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 104)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingSwolfExplainer) {
                SwolfExplainerSheet(
                    highlightSwolf: records.bestSwolfOverall.map { Double($0) },
                    poolLengthMeters: bestSwolfPoolLength
                )
            }
        }
        .background(Color.clear)
    }

    private var headerBar: some View {
        HStack {
            Text(NSLocalizedString("tab.records", comment: ""))
                .font(.system(size: 31, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(.white)
            Spacer()
            Button {
                PoolHaptics.impact(.light)
                showingSwolfExplainer = true
            } label: {
                HStack(spacing: 4) {
                    Text("SWOLF \(profileStore.targetSwolfLabel) ↓")
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(0.84))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PoolPalette.abyssalCard, in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.94))
        }
    }

    // MARK: - Swiss-Horology 2x2 Cross-Hairline PR Wall (ZERO Colored Nested Boxes!)

    private var prMedalWallCard: some View {
        let bestSwolfDesc: String = {
            guard let best = records.bestSwolfOverall else { return "—" }
            let info = SwolfSummary.evaluate(swolf: Double(best), poolLengthMeters: bestSwolfPoolLength)
            return "\(best) ↓ · \(info.gradeLabel)"
        }()

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.caption)
                    .foregroundStyle(PoolPalette.goldPR)
                Text(NSLocalizedString("pr.wall_title", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }

            if let poolMeters = records.lapRecordsPoolLengthMeters {
                Text(String(format: NSLocalizedString("pr.pool_scope", comment: ""), unit.formatShortPoolLength(poolMeters)))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.54))
            }

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    prCell(
                        title: NSLocalizedString("pr.best_avg_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(records.bestAveragePacePer100Seconds))\(unit.paceUnitLabel)",
                        accent: PoolPalette.aquaGlow
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5)
                    Button {
                        PoolHaptics.impact(.light)
                        showingSwolfExplainer = true
                    } label: {
                        prCell(
                            title: NSLocalizedString("swolf.best_tile_title", comment: ""),
                            value: bestSwolfDesc,
                            accent: PoolPalette.mintLane
                        )
                    }
                    .buttonStyle(.plain)
                }

                Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                HStack(spacing: 0) {
                    prCell(
                        title: NSLocalizedString("pr.longest_swim", comment: ""),
                        value: records.longestSwimMeters.map { unit.formatDistance($0) } ?? "—",
                        accent: .white
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5)
                    prCell(
                        title: NSLocalizedString("pr.fastest_lap", comment: ""),
                        value: records.fastestLapSeconds.map { SwimFormatters.formatLapTime($0) } ?? "—",
                        accent: PoolPalette.goldPR
                    )
                }
            }

            if !records.bestSwolfByStroke.isEmpty {
                Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SwimStrokeStyle.allCases) { style in
                            if let sw = records.bestSwolfByStroke[style] {
                                HStack(spacing: 6) {
                                    Circle().fill(style.tintColor).frame(width: 6, height: 6)
                                    Text("\(style.localizedTitle) \(sw)")
                                        .font(.caption.weight(.medium).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.84))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.05), in: Capsule())
                                .overlay(Capsule().strokeBorder(PoolPalette.hairlineSubtle, lineWidth: 0.5))
                            }
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private func prCell(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
    }

    // MARK: - English Channel Milestone

    private var englishChannelMilestoneCard: some View {
        let pct = min(1.0, records.englishChannelPercent / 100.0)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(NSLocalizedString("pr.landmark_title", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: "%.1f%%", records.englishChannelPercent))
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.aquaGlow)
            }

            let milestoneKey = unit == .imperial ? "pr.landmark_desc_imperial" : "pr.landmark_desc"
            let milestonePools = unit == .imperial
                ? Int((unit.convertMeters(records.yearlyDistanceMeters) / 50.0).rounded())
                : records.olympicPoolLengthsYearly
            Text(String(
                format: NSLocalizedString(milestoneKey, comment: ""),
                unit.formatDistance(records.yearlyDistanceMeters),
                milestonePools
            ))
            .font(.caption)
            .foregroundStyle(.white.opacity(0.54))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(PoolPalette.aquaGlow)
                        .frame(width: max(8, geo.size.width * pct))
                }
            }
            .frame(height: 4.5)
        }
        .poolCard()
    }

    // MARK: - SWOLF Efficiency Trend

    private var swolfTrendCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("trends.swolf_title", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Button {
                    PoolHaptics.impact(.light)
                    showingSwolfExplainer = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.46))
                }
                .buttonStyle(.plain)
                Spacer()
                if !storeManager.isPro {
                    Button(action: onShowPaywall) {
                        Text("PRO")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.80))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.white.opacity(0.07), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.94))
                }
            }

            if let bestSwolf = records.bestSwolfOverall {
                SwolfVisualGauge(
                    swolfValue: Double(bestSwolf),
                    poolLengthMeters: bestSwolfPoolLength
                )
            }

            if swolfTrendPoints.count < 2 {
                Text(NSLocalizedString("trends.need_more_swims", comment: ""))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.54))
                    .padding(.vertical, 14)
            } else {
                ZStack {
                    Chart(Array(swolfTrendPoints.enumerated()), id: \.offset) { _, pt in
                        AreaMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PoolPalette.mintLane.opacity(0.22), PoolPalette.mintLane.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(PoolPalette.mintLane)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        PointMark(
                            x: .value("Date", pt.date),
                            y: .value("SWOLF", pt.swolf)
                        )
                        .foregroundStyle(.white)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(Color.white.opacity(0.07))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.42))
                        }
                    }
                    .chartXAxis {
                        AxisMarks {
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.44))
                        }
                    }
                    .frame(height: 164)
                    .blur(radius: storeManager.isPro ? 0 : 4.5)

                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            HStack(spacing: 6) {
                                Image(systemName: "lock.open.fill")
                                    .font(.caption.bold())
                                Text(NSLocalizedString("trends.unlock_pro", comment: ""))
                                    .font(.subheadline.bold())
                            }
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(Color.white, in: Capsule())
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.96))
                        .accessibilityIdentifier("trendsUnlockProButton")
                    }
                }
            }
        }
        .poolCard()
    }

    // MARK: - CSS Calculator (Hairline Divided — Zero Nested Blue Box)

    private var cssCalculatorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(NSLocalizedString("css.title", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(NSLocalizedString("css.subtitle", comment: ""))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.52))
            }

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("400\(unit.shortUnit)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.52))
                    HStack(spacing: 2) {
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
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(PoolPalette.hairline)
                    .frame(width: 0.5, height: 48)
                    .padding(.horizontal, 12)

                VStack(alignment: .leading, spacing: 4) {
                    Text("200\(unit.shortUnit)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.52))
                    HStack(spacing: 2) {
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
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let css = cssResult {
                Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                VStack(spacing: 10) {
                    HStack {
                        Text(NSLocalizedString("css.threshold_label", comment: ""))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(SwimFormatters.formatPace(css.cssPacePer100Seconds))\(unit.paceUnitLabel)")
                            .font(.title3.bold().monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }

                    cssZoneRow(
                        label: NSLocalizedString("css.zone_easy", comment: ""),
                        range: "\(SwimFormatters.formatPace(css.easyMinPace)) – \(SwimFormatters.formatPace(css.easyMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.mintLane
                    )
                    cssZoneRow(
                        label: NSLocalizedString("css.zone_threshold", comment: ""),
                        range: "\(SwimFormatters.formatPace(css.thresholdMinPace)) – \(SwimFormatters.formatPace(css.thresholdMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.aquaGlow
                    )
                    cssZoneRow(
                        label: NSLocalizedString("css.zone_sprint", comment: ""),
                        range: "< \(SwimFormatters.formatPace(css.sprintMaxPace))\(unit.paceUnitLabel)",
                        color: PoolPalette.goldPR
                    )
                }
            }
        }
        .poolCard()
    }

    private func cssZoneRow(label: String, range: String, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.68))
            Spacer()
            Text(range).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.white)
        }
    }
}
