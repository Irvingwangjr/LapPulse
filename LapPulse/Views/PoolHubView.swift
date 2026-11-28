import Charts
import SwiftUI

struct PoolHubView: View {
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo

    let sessions: [SwimSession]
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let monthlyGoalMeters: Double
    let weeklyGoalMeters: Double
    let onShowPaywall: () -> Void
    let onShowManualAdd: () -> Void
    let onSwitchToLog: () -> Void
    let onSessionReviewed: () -> Void

    private var monthlyProgress: Double {
        guard monthlyGoalMeters > 0 else { return 0 }
        return min(1.0, records.monthlyDistanceMeters / monthlyGoalMeters)
    }

    private var weeklyProgress: Double {
        guard weeklyGoalMeters > 0 else { return 0 }
        return min(1.0, records.weeklyDistanceMeters / weeklyGoalMeters)
    }

    private var latestSession: SwimSession? {
        sessions.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        if sessions.isEmpty {
                            emptyOnboardingCard
                        } else {
                            if swimRepo.useDemoData && swimRepo.healthKitSessions.isEmpty {
                                demoModeBanner
                            }

                            goalHeroCard

                            if let latest = latestSession {
                                latestSwimDebriefCard(session: latest)
                            }

                            monthlyCalendarCard
                            monthlyBarTrendCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("LapPulse")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            HStack(spacing: 4) {
                                Image(systemName: "crown.fill")
                                    .font(.caption2.bold())
                                Text("Pro")
                                    .font(.caption.bold())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                LinearGradient(
                                    colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                        }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: onShowManualAdd) {
                        Image(systemName: "plus.circle.fill")
                    }
                    Button {
                        Task { await swimRepo.requestHealthKitAndSync() }
                    } label: {
                        if swimRepo.isLoading {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                    }
                }
            }
        }
    }

    private var emptyOnboardingCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(PoolPalette.aquaGlow.opacity(0.18))
                    .frame(width: 82, height: 82)
                Image(systemName: "figure.pool.swim")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(PoolPalette.poolBlue)
            }

            VStack(spacing: 6) {
                Text(NSLocalizedString("hub.welcome_title", comment: ""))
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text(NSLocalizedString("hub.welcome_subtitle", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                Button {
                    Task { await swimRepo.requestHealthKitAndSync() }
                } label: {
                    Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                        .font(.headline)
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

                Button {
                    withAnimation {
                        swimRepo.useDemoData = true
                    }
                } label: {
                    Label(NSLocalizedString("hub.try_demo", comment: ""), systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(PoolPalette.poolBlue.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button(action: onShowManualAdd) {
                    Text(NSLocalizedString("hub.log_manual", comment: ""))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }
        }
        .poolCard(cornerRadius: 26, padding: 24)
        .padding(.top, 24)
    }

    private var demoModeBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(PoolPalette.aquaGlow)
            Text(NSLocalizedString("hub.demo_banner", comment: ""))
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
            Spacer()
            Button(NSLocalizedString("hub.sync_now", comment: "")) {
                Task { await swimRepo.requestHealthKitAndSync() }
            }
            .font(.caption.bold())
            .buttonStyle(.borderedProminent)
            .tint(PoolPalette.poolBlue)
            .controlSize(.mini)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(PoolPalette.aquaGlow.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var goalHeroCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [PoolPalette.deepOcean, Color(poolHex: "#0369A1"), PoolPalette.aquaGlow],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(NSLocalizedString("hub.monthly_distance", comment: ""))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))

                    Text(unit.formatDistance(records.monthlyDistanceMeters))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    HStack(spacing: 12) {
                        Label(
                            String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak),
                            systemImage: "flame.fill"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(poolHex: "#FDE68A"))

                        if let swolf = records.bestSwolfOverall {
                            Label("SWOLF \(swolf)", systemImage: "bolt.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }

                    Text(String(
                        format: NSLocalizedString("hub.weekly_goal_line", comment: ""),
                        unit.formatDistance(records.weeklyDistanceMeters),
                        unit.formatDistance(weeklyGoalMeters),
                        Int((weeklyProgress * 100).rounded())
                    ))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.82))
                }

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.22), lineWidth: 10)
                        .frame(width: 82, height: 82)
                    Circle()
                        .trim(from: 0, to: monthlyProgress)
                        .stroke(
                            Color(poolHex: "#A5F3FC"),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 82, height: 82)
                    VStack(spacing: 0) {
                        Text("\(Int((monthlyProgress * 100).rounded()))%")
                            .font(.headline.bold().monospacedDigit())
                            .foregroundStyle(.white)
                        Text(NSLocalizedString("hub.goal_short", comment: ""))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.78))
                    }
                }
            }
            .padding(20)
        }
        .shadow(color: PoolPalette.poolBlue.opacity(0.28), radius: 16, y: 8)
    }

    private func latestSwimDebriefCard(session: SwimSession) -> some View {
        let m = SwimAnalyticsEngine.analyze(session: session, allSessions: sessions)
        let isPR = records.prSessionIDs.contains(session.id)

        return NavigationLink {
            SwimDetailView(
                session: session,
                allSessions: sessions,
                records: records,
                unit: unit,
                onSessionReviewed: onSessionReviewed
            )
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(NSLocalizedString("hub.latest_swim", comment: ""))
                        .font(.headline.bold())
                        .foregroundStyle(.primary)
                    if isPR {
                        Text("NEW PR")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(PoolPalette.goldPR, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text(session.startDate.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 10) {
                    miniMetric(
                        label: NSLocalizedString("metric.distance", comment: ""),
                        value: unit.formatDistance(m.totalDistanceMeters),
                        color: PoolPalette.poolBlue
                    )
                    miniMetric(
                        label: NSLocalizedString("metric.active_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                        color: PoolPalette.aquaGlow
                    )
                    miniMetric(
                        label: "SWOLF",
                        value: m.averageSwolf.map { String(format: "%.0f", $0) } ?? "—",
                        color: PoolPalette.mintLane
                    )
                }

                if let insight = m.coachInsights.first {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: insight.icon)
                            .font(.caption.bold())
                            .foregroundStyle(Color(poolHex: insight.accentHex))
                            .padding(.top, 2)
                        Text(insight.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(poolHex: insight.accentHex).opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .poolCard()
        }
        .buttonStyle(.plain)
    }

    private func miniMetric(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var monthlyCalendarCard: some View {
        let cal = Calendar.current
        let now = Date()
        let range = cal.range(of: .day, in: .month, for: now) ?? (1..<31)
        let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let leadingBlanks = max(0, cal.component(.weekday, from: firstOfMonth) - 1)

        var distByDay: [Int: Double] = [:]
        for s in sessions where cal.isDate(s.startDate, equalTo: now, toGranularity: .month) {
            let d = cal.component(.day, from: s.startDate)
            let m = SwimAnalyticsEngine.analyze(session: s)
            distByDay[d, default: 0] += m.totalDistanceMeters
        }

        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(NSLocalizedString("hub.swim_calendar", comment: ""))
                    .font(.headline.bold())
                Spacer()
                Button(action: onSwitchToLog) {
                    Text(NSLocalizedString("hub.see_all_swims", comment: ""))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PoolPalette.poolBlue)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<leadingBlanks, id: \.self) { _ in
                    Color.clear.frame(height: 30)
                }
                ForEach(Array(range), id: \.self) { day in
                    let dist = distByDay[day] ?? 0
                    let hasSwim = dist > 0
                    let intensity = min(1.0, max(0.35, dist / 2000.0))
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(hasSwim ? PoolPalette.poolBlue.opacity(intensity) : Color.primary.opacity(0.05))
                            .frame(height: 30)
                        Text("\(day)")
                            .font(.caption2.weight(hasSwim ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(hasSwim ? .white : .secondary)
                    }
                }
            }
        }
        .poolCard()
    }

    private var monthlyBarTrendCard: some View {
        let cal = Calendar.current
        let recent = Array(sessions.prefix(8).reversed())

        return VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("hub.recent_volume", comment: ""))
                .font(.headline.bold())

            Chart(recent) { s in
                let m = SwimAnalyticsEngine.analyze(session: s)
                let label = "\(cal.component(.month, from: s.startDate))/\(cal.component(.day, from: s.startDate))"
                BarMark(
                    x: .value("Date", label),
                    y: .value("Distance", unit.convertMeters(m.totalDistanceMeters))
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .cornerRadius(6)
            }
            .frame(height: 150)
        }
        .poolCard()
    }
}
