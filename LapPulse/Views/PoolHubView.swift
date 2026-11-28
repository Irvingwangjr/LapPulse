import Charts
import SwiftUI

struct PoolHubView: View {
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo
    @Environment(SwimmerProfileStore.self) private var profileStore

    let sessions: [SwimSession]
    let metricsByID: [String: SwimSessionMetrics]
    let habitGrid: SwimHabitGridSnapshot
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let monthlyGoalMeters: Double
    let weeklyGoalMeters: Double
    let onShowPaywall: () -> Void
    let onShowManualAdd: () -> Void
    let onSwitchToLog: () -> Void
    let onEditProfile: () -> Void
    let onSessionReviewed: () -> Void

    @State private var ringAnimated = false
    @State private var showingSwolfExplainer = false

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
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    editorialHeader

                    if sessions.isEmpty {
                        emptyOnboardingCard
                    } else {
                        if swimRepo.useDemoData && swimRepo.healthKitSessions.isEmpty {
                            demoModeBanner
                        }

                        goalHeroCard
                            .poolScrollMotion()

                        SwimHabitGridCard(
                            sessions: sessions,
                            metricsByID: metricsByID,
                            gridSnapshot: habitGrid,
                            records: records,
                            unit: unit,
                            weeklyGoalSessions: profileStore.weeklySessions,
                            onQuickLogToday: onShowManualAdd,
                            onSeeAllSwims: onSwitchToLog
                        )
                        .poolScrollMotion()

                        if let latest = latestSession {
                            latestSwimDebriefCard(session: latest)
                                .poolScrollMotion()
                        }

                        monthlyBarTrendCard
                            .poolScrollMotion()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 102)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                withAnimation(PoolMotion.gentle.delay(0.1)) {
                    ringAnimated = true
                }
            }
            .sheet(isPresented: $showingSwolfExplainer) {
                SwolfExplainerSheet(
                    highlightSwolf: records.bestSwolfOverall.map { Double($0) },
                    poolLengthMeters: profileStore.poolLengthMeters
                )
            }
        }
        .background(Color.clear)
    }

    // MARK: - Editorial Header

    private var editorialHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("LapPulse")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            HStack(spacing: 4) {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("PRO")
                                    .font(.system(size: 10, weight: .heavy))
                            }
                            .foregroundStyle(Color(poolHex: "#040C18"))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                LinearGradient(
                                    colors: [PoolPalette.aquaGlow, Color(poolHex: "#38BDF8")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.92))
                    }
                }

                Button(action: onEditProfile) {
                    HStack(spacing: 6) {
                        PoolPulseDot(color: PoolPalette.aquaGlow, size: 6)
                        Text("\(unit.formatShortPoolLength(profileStore.poolLengthMeters)) · \(profileStore.favoriteStroke.localizedTitle) · SWOLF \(profileStore.targetSwolfLabel)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                Button {
                    PoolHaptics.impact(.light)
                    Task { await swimRepo.requestHealthKitAndSync() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.09))
                            .frame(width: 40, height: 40)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8))
                        if swimRepo.isLoading {
                            ProgressView().tint(.white).controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))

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
                            .shadow(color: PoolPalette.poolBlue.opacity(0.45), radius: 10, y: 4)
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
            }
        }
        .padding(.bottom, 2)
    }

    // MARK: - Empty State

    private var emptyOnboardingCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(PoolPalette.aquaGlow.opacity(0.20))
                    .frame(width: 84, height: 84)
                Image(systemName: "figure.pool.swim")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(PoolPalette.aquaGlow)
            }

            VStack(spacing: 6) {
                Text(NSLocalizedString("hub.welcome_title", comment: ""))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text(NSLocalizedString("hub.welcome_subtitle", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                Button {
                    PoolHaptics.impact(.medium)
                    Task { await swimRepo.requestHealthKitAndSync() }
                } label: {
                    Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                        .font(.headline.bold())
                        .foregroundStyle(Color(poolHex: "#040C18"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.96))

                Button {
                    PoolHaptics.impact(.light)
                    withAnimation(PoolMotion.bouncy) {
                        swimRepo.useDemoData = true
                    }
                } label: {
                    Label(NSLocalizedString("hub.try_demo", comment: ""), systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.96))
            }
        }
        .poolCard(cornerRadius: 28, padding: 24)
        .padding(.top, 16)
    }

    // MARK: - Demo Banner

    private var demoModeBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(PoolPalette.aquaGlow)
            Text(NSLocalizedString("hub.demo_banner", comment: ""))
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.86))
                .lineLimit(2)
            Spacer()
            Button {
                PoolHaptics.impact(.medium)
                Task { await swimRepo.requestHealthKitAndSync() }
            } label: {
                Text(NSLocalizedString("hub.sync_now", comment: ""))
                    .font(.caption.bold())
                    .foregroundStyle(Color(poolHex: "#040C18"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(PoolPalette.aquaGlow, in: Capsule())
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.94))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(PoolPalette.aquaGlow.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(PoolPalette.aquaGlow.opacity(0.30), lineWidth: 0.8)
        )
    }

    // MARK: - Apple Watch Ultra / Machined Titanium Hero Goal Monolith

    private var goalHeroCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(poolHex: "#101824"),
                            Color(poolHex: "#090E16"),
                            Color(poolHex: "#0C1420")
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Zero-blur GPU radial studio sheen (100x faster than .blur(56))
            RadialGradient(
                colors: [PoolPalette.aquaGlow.opacity(0.16), Color.clear],
                center: UnitPoint(x: 0.88, y: 0.10),
                startRadius: 6,
                endRadius: 200
            )
            .allowsHitTesting(false)

            VStack(spacing: 18) {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(NSLocalizedString("hub.monthly_distance", comment: ""))
                            .font(.system(size: 11, weight: .semibold))
                            .textCase(.uppercase)
                            .tracking(1.5)
                            .foregroundStyle(.white.opacity(0.50))

                        Text(unit.formatDistance(records.monthlyDistanceMeters))
                            .font(.system(size: 42, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)

                        HStack(spacing: 8) {
                            Label(
                                String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak),
                                systemImage: "flame.fill"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PoolPalette.goldPR)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.06), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.goldPR.opacity(0.25), lineWidth: 0.6))

                            if let swolf = records.bestSwolfOverall {
                                let swInfo = SwolfSummary.evaluate(swolf: Double(swolf), poolLengthMeters: profileStore.poolLengthMeters)
                                Button {
                                    PoolHaptics.impact(.light)
                                    showingSwolfExplainer = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("SWOLF \(swolf) ↓ · \(swInfo.gradeLabel)")
                                            .font(.caption.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.92))
                                        Image(systemName: "questionmark.circle")
                                            .font(.caption2)
                                            .foregroundStyle(PoolPalette.aquaGlow.opacity(0.85))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(0.06), in: Capsule())
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6))
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.94))
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    // Swiss-Precision Thin Titanium Progress Ring
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.09), lineWidth: 8)
                            .frame(width: 88, height: 88)
                        Circle()
                            .trim(from: 0, to: ringAnimated ? monthlyProgress : 0)
                            .stroke(
                                LinearGradient(
                                    colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 88, height: 88)
                            .shadow(color: PoolPalette.aquaGlow.opacity(0.40), radius: 8)
                        VStack(spacing: 1) {
                            Text("\(Int((monthlyProgress * 100).rounded()))%")
                                .font(.headline.bold().monospacedDigit())
                                .foregroundStyle(.white)
                            Text(NSLocalizedString("hub.goal_short", comment: ""))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.50))
                        }
                    }
                }

                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 0.6)

                // Weekly goal hairline bar
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(String(
                            format: NSLocalizedString("hub.weekly_goal_line", comment: ""),
                            unit.formatDistance(records.weeklyDistanceMeters),
                            unit.formatDistance(weeklyGoalMeters),
                            Int((weeklyProgress * 100).rounded())
                        ))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.68))
                        Spacer()
                        Text(unit.formatDistance(monthlyGoalMeters))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.45))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * (ringAnimated ? weeklyProgress : 0)))
                        }
                    }
                    .frame(height: 5)
                }
            }
            .padding(22)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
        )
    }

    // MARK: - Latest Swim Debrief Card

    private func latestSwimDebriefCard(session: SwimSession) -> some View {
        let m = metricsByID[session.id] ?? SwimAnalyticsEngine.analyze(session: session, allSessions: sessions)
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
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(m.primaryStroke.tintColor.opacity(0.22))
                                .frame(width: 30, height: 30)
                            Image(systemName: m.primaryStroke.sfSymbol)
                                .font(.caption.bold())
                                .foregroundStyle(m.primaryStroke.tintColor)
                        }
                        Text(NSLocalizedString("hub.latest_swim", comment: ""))
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                    }
                    if isPR {
                        Text("NEW PR")
                            .font(.system(size: 10, weight: .heavy))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(PoolPalette.goldPR, in: Capsule())
                            .foregroundStyle(Color(poolHex: "#040C18"))
                    }
                    Spacer()
                    Text(session.startDate.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                        .foregroundStyle(.white.opacity(0.4))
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
                        label: NSLocalizedString("swolf.metric_label", comment: ""),
                        value: m.averageSwolf.map {
                            let s = SwolfSummary.evaluate(swolf: $0, poolLengthMeters: session.poolLengthMeters)
                            return "\(s.rawValue) ↓ · \(s.gradeLabel)"
                        } ?? "—",
                        color: PoolPalette.mintLane
                    )
                }

                if let insight = m.coachInsights.first {
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: insight.icon)
                            .font(.caption.bold())
                            .foregroundStyle(Color(poolHex: insight.accentHex))
                            .padding(.top, 2)
                        Text(insight.detail)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.76))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(poolHex: insight.accentHex).opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .poolCard()
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.98))
        .simultaneousGesture(TapGesture().onEnded { PoolHaptics.impact(.light) })
    }

    private func miniMetric(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Monthly Calendar Heatmap

    private var monthlyCalendarCard: some View {
        let cal = Calendar.current
        let now = Date()
        let todayDay = cal.component(.day, from: now)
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
                    .foregroundStyle(.white)
                Spacer()
                Button(action: onSwitchToLog) {
                    HStack(spacing: 4) {
                        Text(NSLocalizedString("hub.see_all_swims", comment: ""))
                        Image(systemName: "chevron.right").font(.caption2.bold())
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PoolPalette.aquaGlow)
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.94))
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<leadingBlanks, id: \.self) { _ in
                    Color.clear.frame(height: 32)
                }
                ForEach(Array(range), id: \.self) { day in
                    let dist = distByDay[day] ?? 0
                    let hasSwim = dist > 0
                    let isToday = day == todayDay
                    let intensity = min(1.0, max(0.38, dist / 2000.0))
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(hasSwim ? PoolPalette.poolBlue.opacity(intensity) : Color.white.opacity(0.05))
                            .frame(height: 32)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(
                                        isToday ? PoolPalette.aquaGlow : (hasSwim ? PoolPalette.aquaGlow.opacity(0.35) : Color.clear),
                                        lineWidth: isToday ? 1.5 : 0.8
                                    )
                            )
                        Text("\(day)")
                            .font(.caption2.weight(hasSwim || isToday ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(hasSwim ? .white : (isToday ? PoolPalette.aquaGlow : .white.opacity(0.45)))
                    }
                }
            }
        }
        .poolCard()
    }

    // MARK: - Recent Volume Bar Trend

    private var monthlyBarTrendCard: some View {
        let cal = Calendar.current
        let recent = Array(sessions.prefix(8).reversed())

        return VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("hub.recent_volume", comment: ""))
                .font(.headline.bold())
                .foregroundStyle(.white)

            Chart(recent) { s in
                let m = metricsByID[s.id] ?? SwimAnalyticsEngine.analyze(session: s)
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
                .cornerRadius(7)
            }
            .chartYAxis {
                AxisMarks(position: .leading) {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(Color.white.opacity(0.12))
                    AxisValueLabel()
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .chartXAxis {
                AxisMarks {
                    AxisValueLabel()
                        .foregroundStyle(Color.white.opacity(0.60))
                }
            }
            .frame(height: 155)
        }
        .poolCard()
    }
}
