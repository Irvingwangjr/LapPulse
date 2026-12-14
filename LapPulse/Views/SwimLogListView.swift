import SwiftData
import SwiftUI

struct SwimLogListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo

    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let manualRecords: [ManualSwimRecord]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let onShowPaywall: () -> Void
    let onShowManualAdd: () -> Void
    let onSessionReviewed: () -> Void

    @State private var selectedStroke: SwimStrokeStyle?
    @State private var activeSwipeID: String?
    @State private var selectedDetailSessionID: String?

    private var selectedDetailSession: SwimSession? {
        guard let id = selectedDetailSessionID else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    private var filteredSessions: [SwimSession] {
        guard let selectedStroke else { return sessions }
        return sessions.filter { s in
            (metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s)).primaryStroke == selectedStroke
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 12) {
                    headerBar
                        .padding(.bottom, 2)
                    strokeFilterStrip
                        .padding(.bottom, 4)

                    if filteredSessions.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "figure.pool.swim")
                                .font(.title2)
                                .foregroundStyle(.white.opacity(0.32))
                            Text(NSLocalizedString("log.empty_filter", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.54))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .poolCard()
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("logEmptyFilterView")
                    } else {
                        let monthSections = SwimPeriodEngine.groupByMonth(
                            sessions: filteredSessions,
                            metricsByID: metricsByID,
                            unit: unit
                        )
                        let rowIndexByID = Dictionary(
                            uniqueKeysWithValues: filteredSessions.enumerated().map { ($0.element.id, $0.offset) }
                        )
                        ForEach(monthSections) { section in
                            HStack(alignment: .firstTextBaseline) {
                                Text(section.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.76))
                                Spacer()
                                Text(String(
                                    format: NSLocalizedString("period.section_summary", comment: ""),
                                    section.sessions.count,
                                    unit.formatDistance(section.totalDistanceMeters)
                                ))
                                .font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.44))
                            }
                            .padding(.top, section.id == monthSections.first?.id ? 2 : 10)
                            .padding(.horizontal, 2)

                            ForEach(section.sessions) { session in
                                let idx = rowIndexByID[session.id] ?? 0
                                if session.isManualRecord, let manualObj = manualRecords.first(where: { $0.recordID == session.id }) {
                                    Button {
                                        PoolHaptics.impact(.light)
                                        selectedDetailSessionID = session.id
                                    } label: {
                                        sessionRow(session: session)
                                    }
                                    .buttonStyle(BouncyButtonStyle(scale: 0.985))
                                    .accessibilityIdentifier("swimRow_\(idx)")
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            PoolHaptics.notify(.warning)
                                            modelContext.delete(manualObj)
                                            try? modelContext.save()
                                        } label: {
                                            Label(NSLocalizedString("action.delete", comment: ""), systemImage: "trash")
                                        }
                                    }
                                } else {
                                    Button {
                                        PoolHaptics.impact(.light)
                                        selectedDetailSessionID = session.id
                                    } label: {
                                        sessionRow(session: session)
                                    }
                                    .buttonStyle(BouncyButtonStyle(scale: 0.985))
                                    .accessibilityIdentifier("swimRow_\(idx)")
                                }
                            }
                        }
                    }

                    if !storeManager.isPro && sessions.count > AppConfig.freeItemLimit {
                        Button(action: onShowPaywall) {
                            HStack(spacing: 8) {
                                Image(systemName: "lock.open.fill")
                                    .font(.subheadline.weight(.semibold))
                                Text(String(
                                    format: NSLocalizedString("log.unlock_history_cta", comment: ""),
                                    sessions.count
                                ))
                                .font(.subheadline.bold())
                            }
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 104)
            }
            .refreshable {
                await swimRepo.requestHealthKitAndSync()
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: Binding(
                get: { selectedDetailSession != nil },
                set: { if !$0 { selectedDetailSessionID = nil } }
            )) {
                if let detail = selectedDetailSession {
                    let manualObj = manualRecords.first(where: { $0.recordID == detail.id })
                    let globalIdx = sessions.firstIndex(where: { $0.id == detail.id }) ?? 0
                    NavigationStack {
                        SwimDetailView(
                            session: detail,
                            allSessions: sessions,
                            records: records,
                            unit: unit,
                            isRecentFreeSession: globalIdx < AppConfig.freeItemLimit,
                            onSessionReviewed: onSessionReviewed,
                            onDeleteManual: manualObj.map { obj in
                                {
                                    modelContext.delete(obj)
                                    try? modelContext.save()
                                    selectedDetailSessionID = nil
                                }
                            }
                        )
                        .environment(storeManager)
                    }
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(28)
                }
            }
        }
        .background(Color.clear)
    }

    private var headerBar: some View {
        HStack {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(NSLocalizedString("tab.log", comment: ""))
                    .font(.system(size: 31, weight: .bold))
                    .tracking(-0.6)
                    .foregroundStyle(.white)
                Text("\(sessions.count)")
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.36))
            }
            Spacer()
            Button(action: onShowManualAdd) {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 36, height: 36)
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(PoolPalette.abyssalBase)
                }
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.90))
        }
    }

    private var strokeFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterPill(title: NSLocalizedString("filter.all", comment: ""), isSelected: selectedStroke == nil) {
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) { selectedStroke = nil }
                }
                .accessibilityIdentifier("strokeFilter_all")
                ForEach([SwimStrokeStyle.freestyle, .breaststroke, .backstroke, .butterfly]) { style in
                    filterPill(title: style.localizedTitle, isSelected: selectedStroke == style) {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) { selectedStroke = style }
                    }
                    .accessibilityIdentifier("strokeFilter_\(style.rawValue)")
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected ? Color.white : PoolPalette.abyssalCard,
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(isSelected ? Color.clear : PoolPalette.hairline, lineWidth: 0.5)
                )
                .foregroundStyle(isSelected ? PoolPalette.abyssalBase : .white.opacity(0.76))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.95))
    }

    private func sessionRow(session: SwimSession) -> some View {
        let m = metricsByID[session.id] ?? SwimAnalyticsEngine.analyze(session: session, unit: unit)
        let isPR = records.prSessionIDs.contains(session.id)

        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                Capsule()
                    .fill(m.primaryStroke.tintColor)
                    .frame(width: 3, height: 34)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(unit.formatDistance(m.totalDistanceMeters))
                            .font(.headline.bold().monospacedDigit())
                            .foregroundStyle(.white)
                        if isPR {
                            Text("PR")
                                .font(.system(size: 9.5, weight: .bold))
                                .tracking(0.5)
                                .foregroundStyle(PoolPalette.goldPR)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(PoolPalette.goldPR.opacity(0.14), in: Capsule())
                        }
                        if let rpeVal = session.effortRPE, let rpe = SwimEffortLevel(rawValue: rpeVal) {
                            Text("RPE \(rpe.rawValue)")
                                .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.66))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.07), in: Capsule())
                        }
                        if session.source == .sample && !sessions.allSatisfy({ $0.source == .sample }) {
                            Text(NSLocalizedString("source.sample", comment: ""))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(PoolPalette.aquaGlow.opacity(0.90))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(PoolPalette.aquaGlow.opacity(0.14), in: Capsule())
                        }
                        if session.hasUserEdits {
                            Image(systemName: "wrench.and.screwdriver.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.48))
                        }
                    }

                    let poolLabel = session.isOpenWater
                        ? NSLocalizedString("pool.open_water", comment: "")
                        : unit.formatShortPoolLength(session.poolLengthMeters)
                    let subtitleLine = "\(m.primaryStroke.localizedTitle) · \(SwimFormatters.formatCompactDateTime(session.startDate)) · \(poolLabel)"

                    Text(subtitleLine)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.56))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .layoutPriority(1)

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if let swolf = m.averageSwolf {
                        Text("SWOLF \(Int(swolf.rounded())) ↓")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(PoolPalette.mintLane)
                            .lineLimit(1)
                    } else {
                        Text(SwimFormatters.formatDuration(m.activeDurationSeconds))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.46))
                            .lineLimit(1)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }

            if m.strokeBreakdown.count >= 2 {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        let gap: CGFloat = 2.5
                        let usableWidth = max(1, geo.size.width - CGFloat(m.strokeBreakdown.count - 1) * gap)
                        let rawWeights = m.strokeBreakdown.map { max(0.04, $0.distanceMeters / max(1.0, m.totalDistanceMeters)) }
                        let weightSum = max(0.001, rawWeights.reduce(0, +))
                        HStack(spacing: gap) {
                            ForEach(Array(m.strokeBreakdown.enumerated()), id: \.element.id) { idx, slice in
                                Capsule()
                                    .fill(slice.style.tintColor)
                                    .frame(width: max(4, usableWidth * CGFloat(rawWeights[idx] / weightSum)))
                            }
                        }
                    }
                    .frame(height: 2.5)

                    HStack(spacing: 10) {
                        ForEach(m.strokeBreakdown.prefix(3)) { slice in
                            HStack(spacing: 4) {
                                Circle().fill(slice.style.tintColor).frame(width: 5, height: 5)
                                Text("\(slice.style.localizedTitle) \(unit.formatDistance(slice.distanceMeters))")
                                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.56))
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .padding(.leading, 15)
            }
        }
        .poolCard(cornerRadius: 16, padding: 15)
    }
}
