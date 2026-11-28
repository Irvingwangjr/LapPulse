import SwiftData
import SwiftUI

struct SwimLogListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var storeManager

    let sessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let onShowPaywall: () -> Void
    let onShowManualAdd: () -> Void
    let onSessionReviewed: () -> Void

    @State private var selectedStroke: SwimStrokeStyle?

    private var filteredSessions: [SwimSession] {
        guard let selectedStroke else { return sessions }
        return sessions.filter { s in
            SwimAnalyticsEngine.analyze(session: s).primaryStroke == selectedStroke
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        strokeFilterStrip

                        if filteredSessions.isEmpty {
                            Text(NSLocalizedString("log.empty_filter", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 32)
                        } else {
                            ForEach(Array(filteredSessions.enumerated()), id: \.element.id) { idx, session in
                                let isLocked = !storeManager.isPro && idx >= AppConfig.freeItemLimit
                                if isLocked {
                                    Button(action: onShowPaywall) {
                                        sessionRow(session: session, locked: true)
                                    }
                                    .buttonStyle(.plain)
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
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if !storeManager.isPro && sessions.count > AppConfig.freeItemLimit {
                            Button(action: onShowPaywall) {
                                HStack {
                                    Image(systemName: "lock.open.fill")
                                    Text(String(
                                        format: NSLocalizedString("log.unlock_history_cta", comment: ""),
                                        sessions.count
                                    ))
                                    .font(.subheadline.bold())
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(
                                        colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle(NSLocalizedString("tab.log", comment: ""))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onShowManualAdd) {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
        }
    }

    private var strokeFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterPill(title: NSLocalizedString("filter.all", comment: ""), isSelected: selectedStroke == nil) {
                    selectedStroke = nil
                }
                ForEach([SwimStrokeStyle.freestyle, .breaststroke, .backstroke, .butterfly]) { style in
                    filterPill(title: style.localizedTitle, isSelected: selectedStroke == style) {
                        selectedStroke = style
                    }
                }
            }
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? PoolPalette.poolBlue : Color.primary.opacity(0.08),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func sessionRow(session: SwimSession, locked: Bool) -> some View {
        let m = SwimAnalyticsEngine.analyze(session: session)
        let isPR = records.prSessionIDs.contains(session.id)

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(m.primaryStroke.tintColor.opacity(0.16))
                    .frame(width: 48, height: 48)
                Image(systemName: locked ? "lock.fill" : m.primaryStroke.sfSymbol)
                    .font(.title3.bold())
                    .foregroundStyle(locked ? .secondary : m.primaryStroke.tintColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(unit.formatDistance(m.totalDistanceMeters))
                        .font(.headline.bold().monospacedDigit())
                        .foregroundStyle(.primary)
                    if isPR {
                        Text("PR")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(PoolPalette.goldPR, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    if session.hasUserEdits {
                        Image(systemName: "wrench.and.screwdriver.fill")
                            .font(.caption2)
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                }

                Text("\(session.startDate.formatted(date: .abbreviated, time: .shortened)) • \(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text("\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(PoolPalette.poolBlue)
                if let sw = m.averageSwolf {
                    Text("SWOLF \(Int(sw.rounded()))")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .opacity(locked ? 0.62 : 1.0)
        .poolCard(cornerRadius: 18, padding: 14)
    }
}
