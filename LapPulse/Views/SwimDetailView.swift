import Charts
import SwiftUI

struct SwimDetailView: View {
    let session: SwimSession
    let allSessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let onSessionReviewed: () -> Void

    @State private var chartMode = 0 // 0: Pace, 1: SWOLF
    @State private var showingLapFixer = false
    @State private var showingShareCard = false
    @State private var showingSwolfGuide = false

    private var metrics: SwimSessionMetrics {
        SwimAnalyticsEngine.analyze(session: session, allSessions: allSessions)
    }

    private var isPRSession: Bool {
        records.prSessionIDs.contains(session.id)
    }

    var body: some View {
        ZStack {
            PoolBackdrop()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    heroTelemetryCard
                    if session.effortRPE != nil || !session.gearTags.isEmpty || !session.notes.isEmpty {
                        sessionContextCard
                    }
                    coachInsightsCard
                    if metrics.activeLaps.count >= 2 {
                        lapChartsCard
                    }
                    if !metrics.strokeBreakdown.isEmpty {
                        strokeBreakdownCard
                    }
                    if hasHeartRateZones {
                        heartRateZonesCard
                    }
                    lapSplitsTableCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 108)
            }
        }
        .navigationTitle(session.startDate.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    PoolHaptics.impact(.light)
                    showingLapFixer = true
                } label: {
                    Image(systemName: "wrench.and.screwdriver.fill")
                }
                .accessibilityLabel(NSLocalizedString("fixer.title", comment: ""))

                Button {
                    PoolHaptics.impact(.light)
                    showingShareCard = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(NSLocalizedString("share.card_title", comment: ""))
            }
        }
        .sheet(isPresented: $showingLapFixer) {
            LapFixerSheet(session: session, unit: unit)
        }
        .sheet(isPresented: $showingShareCard) {
            SwimShareCardSheet(
                session: session,
                metrics: metrics,
                records: records,
                unit: unit,
                isPR: isPRSession
            )
        }
        .sheet(isPresented: $showingSwolfGuide) {
            SwolfExplainerSheet(
                highlightSwolf: metrics.averageSwolf,
                poolLengthMeters: session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0
            )
        }
        .onAppear {
            onSessionReviewed()
        }
    }

    private var hasHeartRateZones: Bool {
        session.heartRateZoneMinutes.values.reduce(0, +) > 0.5
    }

    private var heroTelemetryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: metrics.primaryStroke.sfSymbol)
                        .foregroundStyle(Color(poolHex: "#A5F3FC"))
                    Text(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.88))
                    Text("•")
                        .foregroundStyle(.white.opacity(0.45))
                    Text(session.sourceName)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(1)
                }
                Spacer()
                if isPRSession {
                    Text("NEW PR")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(PoolPalette.goldPR, in: Capsule())
                        .foregroundStyle(.white)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text(unit.formatDistance(metrics.totalDistanceMeters))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Spacer()
                if session.hasUserEdits {
                    Label(NSLocalizedString("detail.edited_badge", comment: ""), systemImage: "checkmark.seal.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                        .foregroundStyle(.white)
                }
            }

            // Explicitly separates Active Swim Pace from Rest Time (solves #1 Strava/Apple Fitness pain!)
            HStack(spacing: 10) {
                heroPill(
                    label: NSLocalizedString("metric.active_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(metrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)"
                )
                heroPill(
                    label: NSLocalizedString("metric.active_time", comment: ""),
                    value: SwimFormatters.formatDuration(metrics.activeDurationSeconds)
                )
                heroPill(
                    label: NSLocalizedString("metric.rest_time", comment: ""),
                    value: SwimFormatters.formatDuration(metrics.restDurationSeconds)
                )
            }

            HStack(spacing: 10) {
                Button {
                    PoolHaptics.impact(.light)
                    showingSwolfGuide = true
                } label: {
                    HStack(spacing: 4) {
                        Text("SWOLF")
                            .font(.caption2.bold())
                        Text(metrics.averageSwolf.map { String(format: "%.0f", $0) } ?? "—")
                            .font(.subheadline.bold().monospacedDigit())
                        if let grade = metrics.swolfGradeLocalized {
                            Text("· \(grade)")
                                .font(.caption2)
                        }
                        Image(systemName: "info.circle")
                            .font(.caption2)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.16), in: Capsule())
                }
                .buttonStyle(.plain)

                if let dps = metrics.averageDPSMeters {
                    Text(String(format: "DPS %.2f %@", unit.convertMeters(dps), unit.shortUnit))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.14), in: Capsule())
                }

                if let hr = session.averageHeartRate {
                    Label("\(Int(hr.rounded())) bpm", systemImage: "heart.fill")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(Color(poolHex: "#FDA4AF"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.14), in: Capsule())
                }
            }
        }
        .padding(22)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(poolHex: "#101824"), Color(poolHex: "#080D15")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .fill(PoolPalette.aquaGlow.opacity(0.14))
                    .frame(width: 210, height: 210)
                    .blur(radius: 55)
                    .offset(x: 110, y: -60)
                    .allowsHitTesting(false)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.black.opacity(0.5), radius: 20, y: 10)
    }

    private var sessionContextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let rpeVal = session.effortRPE, let rpe = SwimEffortLevel(rawValue: rpeVal) {
                    HStack(spacing: 5) {
                        Circle().fill(rpe.tintColor).frame(width: 7, height: 7)
                        Text("RPE \(rpe.rawValue)/5 · \(rpe.localizedTitle)")
                            .font(.caption.bold())
                            .foregroundStyle(rpe.tintColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(rpe.tintColor.opacity(0.14), in: Capsule())
                }

                Spacer()
            }

            if !session.gearTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(session.gearTags) { gear in
                            HStack(spacing: 5) {
                                Image(systemName: gear.icon)
                                    .font(.caption2)
                                Text(gear.localizedTitle)
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(.white.opacity(0.86))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08), in: Capsule())
                        }
                    }
                }
            }

            if !session.notes.isEmpty {
                Text(session.notes)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .poolCard(cornerRadius: 20, padding: 15)
    }

    private func heroPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var coachInsightsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(NSLocalizedString("detail.coach_debrief", comment: ""), systemImage: "sparkles")
                    .font(.headline.bold())
                Spacer()
                Button {
                    PoolHaptics.impact(.light)
                    showingLapFixer = true
                } label: {
                    Label(NSLocalizedString("detail.fix_laps_cta", comment: ""), systemImage: "wrench.and.screwdriver")
                        .font(.caption.bold())
                        .foregroundStyle(PoolPalette.poolBlue)
                }
            }

            ForEach(metrics.coachInsights) { insight in
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Color(poolHex: insight.accentHex).opacity(0.16))
                            .frame(width: 30, height: 30)
                        Image(systemName: insight.icon)
                            .font(.caption.bold())
                            .foregroundStyle(Color(poolHex: insight.accentHex))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(insight.title)
                            .font(.subheadline.weight(.semibold))
                        Text(insight.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .poolCard()
    }

    private var lapChartsCard: some View {
        let active = metrics.activeLaps
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(NSLocalizedString("detail.lap_chart_title", comment: ""))
                    .font(.headline.bold())
                Spacer()
                Picker("", selection: $chartMode) {
                    Text(NSLocalizedString("metric.pace_short", comment: "")).tag(0)
                    Text("SWOLF").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
            }

            if chartMode == 0 {
                Chart(Array(active.enumerated()), id: \.offset) { idx, lap in
                    if let pace = lap.paceSecondsPer100(unit: unit) {
                        BarMark(
                            x: .value("Lap", idx + 1),
                            y: .value("Pace", pace)
                        )
                        .foregroundStyle(lap.strokeStyle.tintColor)
                        .cornerRadius(4)
                    }
                }
                .frame(height: 170)
                .chartYAxis {
                    AxisMarks(position: .leading) { val in
                        if let sec = val.as(Double.self) {
                            AxisValueLabel(SwimFormatters.formatPace(sec))
                        }
                    }
                }
            } else {
                let swolfLaps = Array(active.enumerated()).compactMap { idx, lap -> (Int, Int)? in
                    guard let s = lap.swolf else { return nil }
                    return (idx + 1, s)
                }
                if swolfLaps.isEmpty {
                    Text(NSLocalizedString("detail.no_swolf_data", comment: ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 20)
                } else {
                    Chart(swolfLaps, id: \.0) { item in
                        LineMark(
                            x: .value("Lap", item.0),
                            y: .value("SWOLF", item.1)
                        )
                        .foregroundStyle(PoolPalette.mintLane)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        AreaMark(
                            x: .value("Lap", item.0),
                            y: .value("SWOLF", item.1)
                        )
                        .foregroundStyle(PoolPalette.mintLane.opacity(0.16))
                    }
                    .frame(height: 170)
                }
            }
        }
        .poolCard()
    }

    private var strokeBreakdownCard: some View {
        let total = max(1.0, metrics.totalDistanceMeters)
        return VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("detail.stroke_breakdown", comment: ""))
                .font(.headline.bold())

            ForEach(metrics.strokeBreakdown) { item in
                let ratio = min(1.0, max(0.06, item.distanceMeters / total))
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label(item.style.localizedTitle, systemImage: item.style.sfSymbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(item.style.tintColor)
                        Spacer()
                        Text(unit.formatDistance(item.distanceMeters))
                            .font(.subheadline.bold().monospacedDigit())
                        Text("· \(SwimFormatters.formatPace(item.pacePer100(unit: unit)))\(unit.paceUnitLabel)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.07))
                            Capsule()
                                .fill(item.style.tintColor)
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 8)

                    HStack(spacing: 12) {
                        Text(String(format: NSLocalizedString("detail.lap_count", comment: ""), item.lapCount))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if let sw = item.averageSwolf {
                            Text(String(format: "SWOLF %.0f", sw))
                                .font(.caption2.bold().monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if let dps = item.averageDPSMeters {
                            Text(String(format: "DPS %.2f %@", unit.convertMeters(dps), unit.shortUnit))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private var heartRateZonesCard: some View {
        let totalMin = max(0.1, session.heartRateZoneMinutes.values.reduce(0, +))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(NSLocalizedString("detail.hr_zones", comment: ""))
                    .font(.headline.bold())
                Spacer()
                if let avg = session.averageHeartRate, let maxH = session.maxHeartRate {
                    Text("\(Int(avg.rounded())) / \(Int(maxH.rounded())) bpm")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(SwimHeartRateZone.allCases) { zone in
                let mins = session.heartRateZoneMinutes[zone.rawValue] ?? 0
                let ratio = min(1.0, mins / totalMin)
                HStack(spacing: 8) {
                    Text(zone.shortLabel)
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(zone.color)
                        .frame(width: 24, alignment: .leading)
                    Text(zone.localizedName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: 72, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.06))
                            Capsule()
                                .fill(zone.color)
                                .frame(width: max(4, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 8)
                    Text(String(format: "%.1fm", mins))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
        .poolCard()
    }

    private var lapSplitsTableCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(NSLocalizedString("detail.lap_splits", comment: ""))
                    .font(.headline.bold())
                Spacer()
                Text(String(format: NSLocalizedString("detail.lap_count", comment: ""), metrics.activeLaps.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(Array(metrics.activeLaps.prefix(24).enumerated()), id: \.offset) { idx, lap in
                HStack {
                    Text("#\(idx + 1)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 32, alignment: .leading)
                    Circle()
                        .fill(lap.strokeStyle.tintColor)
                        .frame(width: 8, height: 8)
                    Text(lap.strokeStyle.localizedTitle)
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text(SwimFormatters.formatLapTime(lap.durationSeconds))
                        .font(.caption.bold().monospacedDigit())
                    Text(lap.swolf.map { "SW \($0)" } ?? "—")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 48, alignment: .trailing)
                }
                if idx < min(23, metrics.activeLaps.count - 1) {
                    Divider().opacity(0.4)
                }
            }
        }
        .poolCard()
    }

    private var swolfExplainerSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(NSLocalizedString("swolf.explain_formula", comment: ""))
                        .font(.headline)
                    Text(NSLocalizedString("swolf.explain_body", comment: ""))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(NSLocalizedString("swolf.explain_apple_watch", comment: ""))
                        .font(.subheadline)
                        .padding(14)
                        .background(PoolPalette.poolBlue.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(20)
            }
            .navigationTitle(NSLocalizedString("swolf.explain_title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("action.done", comment: "")) {
                        showingSwolfGuide = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
