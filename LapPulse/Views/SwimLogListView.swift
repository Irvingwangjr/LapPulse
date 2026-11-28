import SwiftData
import SwiftUI

struct SwimLogListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var storeManager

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

    private var filteredSessions: [SwimSession] {
        guard let selectedStroke else { return sessions }
        return sessions.filter { s in
            (metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s)).primaryStroke == selectedStroke
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    headerBar
                    strokeFilterStrip

                    if filteredSessions.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "figure.pool.swim")
                                .font(.title)
                                .foregroundStyle(.white.opacity(0.35))
                            Text(NSLocalizedString("log.empty_filter", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .poolCard()
                    } else {
                        ForEach(Array(filteredSessions.enumerated()), id: \.element.id) { idx, session in
                            let isLocked = !storeManager.isPro && idx >= AppConfig.freeItemLimit
                            if isLocked {
                                Button(action: onShowPaywall) {
                                    sessionRow(session: session, locked: true)
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.98))
                                .poolScrollMotion()
                            } else if session.isManualRecord, let manualObj = manualRecords.first(where: { $0.recordID == session.id }) {
                                SwipeToDeleteCard(
                                    itemID: session.id,
                                    cornerRadius: 20,
                                    activeSwipeID: $activeSwipeID
                                ) {
                                    modelContext.delete(manualObj)
                                    try? modelContext.save()
                                } content: {
                                    NavigationLink {
                                        SwimDetailView(
                                            session: session,
                                            allSessions: sessions,
                                            records: records,
                                            unit: unit,
                                            onSessionReviewed: onSessionReviewed
                                        )
                                    } label: {
                                        sessionRow(session: session, locked: false)
                                    }
                                    .buttonStyle(BouncyButtonStyle(scale: 0.98))
                                    .simultaneousGesture(TapGesture().onEnded { PoolHaptics.impact(.light) })
                                }
                                .poolScrollMotion()
                            } else {
                                NavigationLink {
                                    SwimDetailView(
                                        session: session,
                                        allSessions: sessions,
                                        records: records,
                                        unit: unit,
                                        onSessionReviewed: onSessionReviewed
                                    )
                                } label: {
                                    sessionRow(session: session, locked: false)
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.98))
                                .simultaneousGesture(TapGesture().onEnded { PoolHaptics.impact(.light) })
                                .poolScrollMotion()
                            }
                        }
                    }

                    if !storeManager.isPro && sessions.count > AppConfig.freeItemLimit {
                        Button(action: onShowPaywall) {
                            HStack(spacing: 8) {
                                Image(systemName: "lock.open.fill")
                                Text(String(
                                    format: NSLocalizedString("log.unlock_history_cta", comment: ""),
                                    sessions.count
                                ))
                                .font(.subheadline.bold())
                            }
                            .foregroundStyle(Color(poolHex: "#040C18"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                LinearGradient(
                                    colors: [PoolPalette.aquaGlow, Color(poolHex: "#38BDF8")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                            )
                            .shadow(color: PoolPalette.aquaGlow.opacity(0.32), radius: 14, y: 6)
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 102)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
        }
        .background(Color.clear)
    }

    private var headerBar: some View {
        HStack {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(NSLocalizedString("tab.log", comment: ""))
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("\(sessions.count)")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.aquaGlow)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(PoolPalette.aquaGlow.opacity(0.16), in: Capsule())
            }
            Spacer()
            Button(action: onShowManualAdd) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 40, height: 40)
                        .shadow(color: PoolPalette.poolBlue.opacity(0.4), radius: 10, y: 4)
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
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
                ForEach([SwimStrokeStyle.freestyle, .breaststroke, .backstroke, .butterfly]) { style in
                    filterPill(title: style.localizedTitle, isSelected: selectedStroke == style) {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) { selectedStroke = style }
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected
                        ? AnyShapeStyle(LinearGradient(colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow], startPoint: .leading, endPoint: .trailing))
                        : AnyShapeStyle(Color.white.opacity(0.08)),
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(isSelected ? Color.clear : Color.white.opacity(0.12), lineWidth: 0.7)
                )
                .foregroundStyle(isSelected ? Color(poolHex: "#040C18") : .white.opacity(0.84))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    private func sessionRow(session: SwimSession, locked: Bool) -> some View {
        let m = metricsByID[session.id] ?? SwimAnalyticsEngine.analyze(session: session)
        let isPR = records.prSessionIDs.contains(session.id)

        return VStack(spacing: 10) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(locked ? Color.white.opacity(0.06) : m.primaryStroke.tintColor.opacity(0.16))
                        .frame(width: 48, height: 48)
                    Image(systemName: locked ? "lock.fill" : m.primaryStroke.sfSymbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(locked ? .white.opacity(0.40) : m.primaryStroke.tintColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(unit.formatDistance(m.totalDistanceMeters))
                            .font(.headline.bold().monospacedDigit())
                            .foregroundStyle(.white)
                        if isPR {
                            Text("PR")
                                .font(.system(size: 10, weight: .heavy))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(PoolPalette.goldPR, in: Capsule())
                                .foregroundStyle(Color(poolHex: "#000000"))
                        }
                        if let rpeVal = session.effortRPE, let rpe = SwimEffortLevel(rawValue: rpeVal) {
                            Text("RPE \(rpe.rawValue)")
                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(rpe.tintColor.opacity(0.18), in: Capsule())
                                .foregroundStyle(rpe.tintColor)
                        }
                        if session.hasUserEdits {
                            Image(systemName: "wrench.and.screwdriver.fill")
                                .font(.caption2)
                                .foregroundStyle(PoolPalette.aquaGlow)
                        }
                    }

                    HStack(spacing: 6) {
                        Text(session.startDate.formatted(date: .abbreviated, time: .shortened))
                        Text("·")
                        Text(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))
                    }
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.52))
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(locked ? .white.opacity(0.45) : PoolPalette.aquaGlow)

                    if let swolf = m.averageSwolf {
                        Text("SWOLF \(Int(swolf.rounded())) ↓")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(PoolPalette.mintLane)
                    } else {
                        Text(SwimFormatters.formatDuration(m.activeDurationSeconds))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.50))
                    }
                }
            }

            // Proportional Multi-Stroke Ribbon when session contains multiple strokes (e.g. 200m Free + 200m Breast)
            if m.strokeBreakdown.count >= 2 && !locked {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        let total = max(1.0, m.totalDistanceMeters)
                        HStack(spacing: 2.5) {
                            ForEach(m.strokeBreakdown) { slice in
                                let share = max(0.06, slice.distanceMeters / total)
                                Capsule()
                                    .fill(slice.style.tintColor)
                                    .frame(width: max(6, (geo.size.width - CGFloat(m.strokeBreakdown.count - 1) * 2.5) * share))
                            }
                        }
                    }
                    .frame(height: 3.5)

                    HStack(spacing: 8) {
                        ForEach(m.strokeBreakdown.prefix(3)) { slice in
                            HStack(spacing: 4) {
                                Circle().fill(slice.style.tintColor).frame(width: 5.5, height: 5.5)
                                Text("\(slice.style.localizedTitle) \(unit.formatDistance(slice.distanceMeters))")
                                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .poolCard(cornerRadius: 20, padding: 14)
        .opacity(locked ? 0.65 : 1.0)
    }
}
