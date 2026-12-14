import Charts
import SwiftUI
import UIKit

struct SwimDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimmerProfileStore.self) private var profileStore: SwimmerProfileStore?

    let session: SwimSession
    let allSessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    var isRecentFreeSession: Bool = true
    let onSessionReviewed: () -> Void
    var showsCloseButton: Bool = true
    var onDeleteManual: (() -> Void)? = nil

    @State private var chartMode = 0 // 0: Pace, 1: SWOLF
    @State private var didApplyInitialChartMode = false
    @State private var showingLapFixer = false
    @State private var showingShareCard = false
    @State private var showingSwolfGuide = false
    @State private var showingLocalPaywall = false
    @State private var localPaywallTrigger = "swim_detail"
    @State private var fitExportItem: FITExportItem?

    private var layoutConfig: SwimDashboardLayoutConfig {
        profileStore?.layoutConfig ?? SwimDashboardLayoutConfig.resolve(
            goal: .paceAndSwolf,
            skillLevel: .intermediate,
            device: .appleWatch
        )
    }

    private var isDeepAnalysisUnlocked: Bool {
        storeManager.isPro || isRecentFreeSession
    }

    private var metrics: SwimSessionMetrics {
        SwimAnalyticsEngine.analyze(session: session, allSessions: allSessions, unit: unit)
    }

    private var isPRSession: Bool {
        records.prSessionIDs.contains(session.id)
    }

    var body: some View {
        ZStack {
            PoolBackdrop()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    borderlessHeroTelemetry
                    if session.effortRPE != nil || !session.gearTags.isEmpty || !session.notes.isEmpty {
                        sessionContextCard
                    }
                    if isDeepAnalysisUnlocked {
                        coachInsightsCard
                        if let focus = metrics.nextSwimFocus {
                            nextSwimFocusCard(focus: focus)
                        }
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
                    } else {
                        lockedDeepAnalysisCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 108)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PoolPalette.abyssalBase.opacity(0.92), for: .navigationBar)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        PoolHaptics.impact(.light)
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.10), in: Circle())
                    }
                    .accessibilityLabel(NSLocalizedString("action.done", comment: ""))
                    .accessibilityIdentifier("swimDetailCloseButton")
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    PoolHaptics.impact(.light)
                    if isDeepAnalysisUnlocked {
                        showingLapFixer = true
                    } else {
                        presentLocalPaywall(trigger: "detail_lap_fixer")
                    }
                } label: {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .foregroundStyle(isDeepAnalysisUnlocked ? .white.opacity(0.86) : .white.opacity(0.45))
                }
                .accessibilityLabel(NSLocalizedString("fixer.title", comment: ""))
                .accessibilityIdentifier("swimDetailFixButton")

                Button {
                    PoolHaptics.impact(.light)
                    if storeManager.isPro {
                        if let url = SwimFITExporter.exportURL(session: session, unit: unit) {
                            LapTelemetry.track("fit_export_tapped")
                            LapObservability.log("export", level: .info, "Exported FIT file")
                            fitExportItem = FITExportItem(url: url)
                        }
                    } else {
                        presentLocalPaywall(trigger: "detail_fit_export")
                    }
                } label: {
                    Image(systemName: "doc.badge.arrow.up")
                        .foregroundStyle(storeManager.isPro ? PoolPalette.aquaGlow : .white.opacity(0.62))
                }
                .accessibilityLabel(NSLocalizedString("detail.export_fit", comment: ""))
                .accessibilityIdentifier("swimDetailFitExportButton")

                Button {
                    PoolHaptics.impact(.light)
                    showingShareCard = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(.white.opacity(0.86))
                }
                .accessibilityLabel(NSLocalizedString("share.card_title", comment: ""))
                .accessibilityIdentifier("swimDetailShareButton")

                if session.isManualRecord, let onDeleteManual {
                    Button(role: .destructive) {
                        PoolHaptics.notify(.warning)
                        onDeleteManual()
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(PoolPalette.coralAlert)
                    }
                    .accessibilityLabel(NSLocalizedString("action.delete", comment: ""))
                    .accessibilityIdentifier("swimDetailDeleteButton")
                }
            }
        }
        .sheet(isPresented: $showingLapFixer) {
            LapFixerSheet(session: session, unit: unit)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingShareCard) {
            SwimShareCardSheet(
                session: session,
                metrics: metrics,
                records: records,
                unit: unit,
                isPR: isPRSession
            )
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingSwolfGuide) {
            SwolfExplainerSheet(
                highlightSwolf: metrics.averageSwolf,
                poolLengthMeters: session.poolLengthMeters > 0 ? session.poolLengthMeters : 25.0
            )
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingLocalPaywall) {
            PaywallView()
                .environment(storeManager)
                .trackLapScreenDwell("paywall", properties: ["trigger": localPaywallTrigger])
        }
        .sheet(item: $fitExportItem) { item in
            FITActivityShareSheet(url: item.url)
                .ignoresSafeArea()
        }
        .onAppear {
            if !didApplyInitialChartMode {
                chartMode = layoutConfig.defaultDetailChartMode
                didApplyInitialChartMode = true
            }
            onSessionReviewed()
        }
        .trackLapScreenDwell("swim_detail", properties: ["is_manual": session.isManualRecord, "is_deep_unlocked": isDeepAnalysisUnlocked])
        .preferredColorScheme(.dark)
    }

    private var hasHeartRateZones: Bool {
        session.heartRateZoneMinutes.values.reduce(0, +) > 0.5
    }

    private func presentLocalPaywall(trigger: String) {
        localPaywallTrigger = trigger
        LapTelemetry.track("paywall_shown", properties: ["trigger": trigger])
        LapObservability.log("paywall", level: .info, "Presented paywall", attributes: ["trigger": trigger])
        showingLocalPaywall = true
    }

    // MARK: - Borderless Editorial Hero Telemetry (Directly on OLED Black — Zero Card-In-Card!)

    private var borderlessHeroTelemetry: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PoolPalette.aquaGlow.opacity(0.86))
                Text(SwimFormatters.formatDetailDateTimeRange(start: session.startDate, end: session.endDate))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                    .accessibilityIdentifier("swimDetailDateTimeLabel")
                Spacer(minLength: 4)
                if isPRSession {
                    Text("PR")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(PoolPalette.goldPR)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(PoolPalette.goldPR.opacity(0.14), in: Capsule())
                }
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(metrics.primaryStroke.tintColor)
                    .frame(width: 7, height: 7)
                Text(metrics.primaryStroke.localizedTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text("·").foregroundStyle(.white.opacity(0.32))
                Text(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.56))
                Text("·").foregroundStyle(.white.opacity(0.32))
                Text(session.sourceName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.46))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(unit.formatDistance(metrics.totalDistanceMeters))
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("swimDetailDistanceLabel")
                Spacer()
                if session.hasUserEdits {
                    Label(NSLocalizedString("detail.edited_badge", comment: ""), systemImage: "checkmark.seal.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.76))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                }
            }

            Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

            // Swiss 3-Column Open Telemetry Strip (Active Pace | Swim Time | Rest Time)
            HStack(spacing: 0) {
                heroMetricCol(
                    label: NSLocalizedString("metric.active_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(metrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                    color: PoolPalette.aquaGlow
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 12)
                heroMetricCol(
                    label: NSLocalizedString("metric.active_time", comment: ""),
                    value: SwimFormatters.formatDuration(metrics.activeDurationSeconds),
                    color: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 12)
                heroMetricCol(
                    label: NSLocalizedString("metric.rest_time", comment: ""),
                    value: SwimFormatters.formatDuration(metrics.restDurationSeconds),
                    color: .white.opacity(0.72)
                )
            }

            // Quiet Hairline Micro-Signals (Edge-to-edge horizontal scroll; ordered by Swimmer Goal!)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(layoutConfig.detailChipOrder) { chip in
                        detailSignalChip(for: chip)
                    }
                }
            }
            .contentMargins(.horizontal, 18, for: .scrollContent)
            .padding(.horizontal, -18)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func detailSignalChip(for chip: SwimDetailChipKind) -> some View {
        switch chip {
        case .swolf:
            Button {
                PoolHaptics.impact(.light)
                showingSwolfGuide = true
            } label: {
                HStack(spacing: 4) {
                    Text("SWOLF")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                    Text(metrics.averageSwolf.map { String(format: "%.0f ↓", $0) } ?? "—")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(PoolPalette.mintLane)
                    if let grade = metrics.averageSwolf.map({ SwolfSummary.evaluate(swolf: $0, poolLengthMeters: session.poolLengthMeters).gradeLabel }) {
                        Text("· \(grade)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    Image(systemName: "info.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.42))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(PoolPalette.abyssalCard, in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
            }
            .buttonStyle(.plain)

        case .calories:
            if let kcal = session.activeEnergyKcal, kcal > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(PoolPalette.goldPR)
                    Text("\(Int(kcal.rounded())) kcal")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.86))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(PoolPalette.abyssalCard, in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                .accessibilityIdentifier("swimDetailCaloriesPill")
            }

        case .dps:
            if let dps = metrics.averageDPSMeters {
                Text(String(format: "DPS %.2f %@", unit.convertMeters(dps), unit.shortUnit))
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PoolPalette.abyssalCard, in: Capsule())
                    .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
            }

        case .heartRate:
            if let hr = session.averageHeartRate {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Color(poolHex: "#FDA4AF"))
                    Text("\(Int(hr.rounded())) bpm")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.84))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(PoolPalette.abyssalCard, in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
            }
        }
    }

    private func heroMetricCol(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sessionContextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let rpeVal = session.effortRPE, let rpe = SwimEffortLevel(rawValue: rpeVal) {
                HStack(spacing: 6) {
                    Circle().fill(rpe.tintColor).frame(width: 6, height: 6)
                    Text("RPE \(rpe.rawValue)/5 · \(rpe.localizedTitle)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.86))
                }
            }

            if !session.gearTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(session.gearTags) { gear in
                            HStack(spacing: 5) {
                                Image(systemName: gear.icon)
                                    .font(.caption2)
                                Text(gear.localizedTitle)
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(.white.opacity(0.78))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.06), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.hairlineSubtle, lineWidth: 0.5))
                        }
                    }
                }
            }

            if !session.notes.isEmpty {
                Text(session.notes)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.70))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .poolCard(cornerRadius: 16, padding: 15)
    }

    private var coachInsightsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("detail.coach_debrief", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    PoolHaptics.impact(.light)
                    showingLapFixer = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "wrench.and.screwdriver")
                            .font(.caption2)
                        Text(NSLocalizedString("detail.fix_laps_cta", comment: ""))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(PoolPalette.aquaGlow)
                }
                .buttonStyle(.plain)
            }

            ForEach(Array(metrics.coachInsights.enumerated()), id: \.element.id) { idx, insight in
                HStack(alignment: .top, spacing: 10) {
                    Capsule()
                        .fill(Color(poolHex: insight.accentHex))
                        .frame(width: 2.5, height: 34)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(insight.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text(insight.detail)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.58))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if idx < metrics.coachInsights.count - 1 {
                    Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                }
            }
        }
        .poolCard()
    }

    private var lapChartsCard: some View {
        let active = metrics.activeLaps
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(NSLocalizedString("detail.lap_chart_title", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Picker("", selection: $chartMode) {
                    Text(NSLocalizedString("metric.pace_short", comment: "")).tag(0)
                    Text("SWOLF").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 144)
            }

            if chartMode == 0 {
                let pacePoints = Array(active.enumerated()).compactMap { idx, lap -> (idx: Int, pace: Double, style: SwimStrokeStyle)? in
                    guard let p = lap.paceSecondsPer100(unit: unit) else { return nil }
                    return (idx + 1, p, lap.strokeStyle)
                }
                let minP = pacePoints.map(\.pace).min() ?? 90
                let maxP = pacePoints.map(\.pace).max() ?? 140
                let span = max(8.0, maxP - minP)
                let yLower = max(30.0, floor((minP - span * 0.25) / 5.0) * 5.0)
                let yUpper = ceil((maxP + span * 0.25) / 5.0) * 5.0

                Chart(pacePoints, id: \.idx) { pt in
                    if pacePoints.count <= 24 {
                        BarMark(
                            x: .value("Lap", pt.idx),
                            yStart: .value("Min", yLower),
                            yEnd: .value("Pace", pt.pace)
                        )
                        .foregroundStyle(pt.style.tintColor)
                        .cornerRadius(3)
                    } else {
                        AreaMark(
                            x: .value("Lap", pt.idx),
                            yStart: .value("Min", yLower),
                            yEnd: .value("Pace", pt.pace)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PoolPalette.aquaGlow.opacity(0.24), PoolPalette.aquaGlow.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Lap", pt.idx),
                            y: .value("Pace", pt.pace)
                        )
                        .foregroundStyle(PoolPalette.aquaGlow)
                        .lineStyle(StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                    }
                }
                .chartYScale(domain: yLower...yUpper)
                .frame(height: 164)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { val in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.white.opacity(0.07))
                        if let sec = val.as(Double.self), sec >= 30 {
                            AxisValueLabel(SwimFormatters.formatPace(sec))
                                .foregroundStyle(Color.white.opacity(0.46))
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks {
                        AxisValueLabel().foregroundStyle(Color.white.opacity(0.42))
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
                        .foregroundStyle(.white.opacity(0.54))
                        .padding(.vertical, 18)
                } else {
                    Chart(swolfLaps, id: \.0) { item in
                        AreaMark(
                            x: .value("Lap", item.0),
                            y: .value("SWOLF", item.1)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [PoolPalette.mintLane.opacity(0.22), PoolPalette.mintLane.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Lap", item.0),
                            y: .value("SWOLF", item.1)
                        )
                        .foregroundStyle(PoolPalette.mintLane)
                        .lineStyle(StrokeStyle(lineWidth: 2.2))
                    }
                    .frame(height: 164)
                    .chartYAxis {
                        AxisMarks(position: .leading) {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(Color.white.opacity(0.07))
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.42))
                        }
                    }
                    .chartXAxis {
                        AxisMarks {
                            AxisValueLabel().foregroundStyle(Color.white.opacity(0.42))
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private var strokeBreakdownCard: some View {
        let total = max(1.0, metrics.totalDistanceMeters)
        return VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("detail.stroke_breakdown", comment: ""))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            ForEach(metrics.strokeBreakdown) { item in
                let ratio = min(1.0, max(0.06, item.distanceMeters / total))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle().fill(item.style.tintColor).frame(width: 6, height: 6)
                            Text(item.style.localizedTitle)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                        }
                        Spacer()
                        Text(unit.formatDistance(item.distanceMeters))
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.white)
                        Text("· \(SwimFormatters.formatPace(item.pacePer100(unit: unit)))\(unit.paceUnitLabel)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.07))
                            Capsule()
                                .fill(item.style.tintColor)
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 4.5)

                    HStack(spacing: 12) {
                        Text(String(format: NSLocalizedString("detail.lap_count", comment: ""), item.lapCount))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.46))
                        if let sw = item.averageSwolf {
                            Text(String(format: "SWOLF %.0f", sw))
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.62))
                        }
                        if let dps = item.averageDPSMeters {
                            Text(String(format: "DPS %.2f %@", unit.convertMeters(dps), unit.shortUnit))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.46))
                        }
                    }
                }
            }
        }
        .poolCard()
    }

    private var heartRateZonesCard: some View {
        let totalMin = max(0.1, session.heartRateZoneMinutes.values.reduce(0, +))
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(NSLocalizedString("detail.hr_zones", comment: ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                if let avg = session.averageHeartRate, let maxH = session.maxHeartRate {
                    Text("\(Int(avg.rounded())) / \(Int(maxH.rounded())) bpm")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))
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
                        .foregroundStyle(.white.opacity(0.56))
                        .frame(width: 72, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.06))
                            Capsule()
                                .fill(zone.color)
                                .frame(width: max(4, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 5)
                    Text(String(format: "%.1fm", mins))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.54))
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
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(String(format: NSLocalizedString("detail.lap_count", comment: ""), metrics.activeLaps.count))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.46))
            }

            ForEach(Array(metrics.activeLaps.prefix(24).enumerated()), id: \.offset) { idx, lap in
                HStack {
                    Text("#\(idx + 1)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.42))
                        .frame(width: 32, alignment: .leading)
                    Circle()
                        .fill(lap.strokeStyle.tintColor)
                        .frame(width: 6, height: 6)
                    Text(lap.strokeStyle.localizedTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.84))
                    Spacer()
                    Text(SwimFormatters.formatLapTime(lap.durationSeconds))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(SwimAnalyticsEngine.validSwolf(for: lap, poolLengthMeters: metrics.poolLengthMeters).map { "SW \($0)" } ?? "—")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(minWidth: 62, alignment: .trailing)
                }
                if idx < min(23, metrics.activeLaps.count - 1) {
                    Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                }
            }
        }
        .poolCard()
    }

    // MARK: - Next Swim 1-Set Actionable Focus (CSS-Grounded)

    private func nextSwimFocusCard(focus: NextSwimFocus) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "flag.checkered")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PoolPalette.aquaGlow)
                Text(NSLocalizedString("detail.next_focus_header", comment: ""))
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(PoolPalette.aquaGlow)
                Spacer()
            }

            Text(focus.title)
                .font(.subheadline.bold())
                .foregroundStyle(.white)

            Text(focus.mainSet)
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(PoolPalette.mintLane)
                .fixedSize(horizontal: false, vertical: true)

            Text(focus.targetCue)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.64))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .poolCard(cornerRadius: 16, padding: 16)
        .accessibilityIdentifier("nextSwimFocusCard")
    }

    // MARK: - Locked Historical Deep Analysis Preview (P0-1 Free-History + Pro-Analysis)

    private var lockedDeepAnalysisCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PoolPalette.aquaGlow)
                Text(NSLocalizedString("detail.pro_deep_title", comment: ""))
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }

            Text(NSLocalizedString("detail.pro_deep_subtitle", comment: ""))
                .font(.caption)
                .foregroundStyle(.white.opacity(0.64))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 8) {
                proLockedBullet(icon: "chart.xyaxis.line", text: NSLocalizedString("detail.pro_deep_feat_laps", comment: ""))
                proLockedBullet(icon: "wrench.and.screwdriver.fill", text: NSLocalizedString("detail.pro_deep_feat_fixer", comment: ""))
                proLockedBullet(icon: "doc.badge.arrow.up", text: NSLocalizedString("detail.pro_deep_feat_fit", comment: ""))
            }
            .padding(.vertical, 2)

            Button {
                PoolHaptics.impact(.medium)
                presentLocalPaywall(trigger: "detail_deep_analysis")
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.open.fill")
                        .font(.subheadline.weight(.semibold))
                    Text(NSLocalizedString("detail.pro_deep_cta", comment: ""))
                        .font(.subheadline.bold())
                }
                .foregroundStyle(PoolPalette.abyssalBase)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.97))
            .accessibilityIdentifier("proDeepAnalysisUnlockButton")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .poolCard(cornerRadius: 16, padding: 18)
    }

    private func proLockedBullet(icon: String, text: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PoolPalette.aquaGlow)
                .frame(width: 16)
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.78))
        }
    }
}

private struct FITExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct FITActivityShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
