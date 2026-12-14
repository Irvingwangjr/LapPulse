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
    @State private var selectedDetailSessionID: String?
    @State private var periodKind: SwimHistoryPeriodKind = .month
    @State private var periodAnchorDate: Date = Date()
    @State private var didUserManuallyNavigatePeriod = false
    @Namespace private var periodNamespace

    private var selectedDetailSession: SwimSession? {
        guard let id = selectedDetailSessionID else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    private var periodSummary: SwimPeriodSummary {
        SwimPeriodEngine.summarize(
            sessions: sessions,
            metricsByID: metricsByID,
            kind: periodKind,
            referenceDate: periodAnchorDate,
            monthlyGoalMeters: monthlyGoalMeters,
            unit: unit
        )
    }

    private var weeklyProgress: Double {
        guard weeklyGoalMeters > 0 else { return 0 }
        return min(1.0, records.weeklyDistanceMeters / weeklyGoalMeters)
    }

    private var latestSession: SwimSession? {
        sessions.first
    }

    private var layoutConfig: SwimDashboardLayoutConfig {
        profileStore.layoutConfig
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    editorialHeader

                    if sessions.isEmpty {
                        emptyOnboardingCard
                    } else {
                        if sessions.allSatisfy({ $0.source == .sample }) {
                            demoModeInlineBar
                        }

                        borderlessGoalHero

                        ForEach(layoutConfig.sectionOrder) { section in
                            switch section {
                            case .habitGrid:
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
                            case .latestDebrief:
                                if let latest = latestSession {
                                    latestSwimDebriefCard(session: latest)
                                }
                            case .volumeTrend:
                                monthlyBarTrendCard
                            }
                        }
                    }
                }
                .animation(PoolMotion.snappy, value: layoutConfig.sectionOrder)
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
            .onAppear {
                autoAnchorToLatestPeriodIfNeeded()
                withAnimation(PoolMotion.gentle.delay(0.08)) {
                    ringAnimated = true
                }
            }
            .onChange(of: sessions.first?.id) { _, _ in
                autoAnchorToLatestPeriodIfNeeded()
            }
            .sheet(isPresented: $showingSwolfExplainer) {
                SwolfExplainerSheet(
                    highlightSwolf: records.bestSwolfOverall.map { Double($0) },
                    poolLengthMeters: records.lapRecordsPoolLengthMeters ?? records.bestSwolfPoolLengthMeters ?? profileStore.poolLengthMeters
                )
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
            }
            .sheet(isPresented: Binding(
                get: { selectedDetailSession != nil },
                set: { if !$0 { selectedDetailSessionID = nil } }
            )) {
                if let detail = selectedDetailSession {
                    NavigationStack {
                        SwimDetailView(
                            session: detail,
                            allSessions: sessions,
                            records: records,
                            unit: unit,
                            isRecentFreeSession: true,
                            onSessionReviewed: onSessionReviewed
                        )
                        .environment(storeManager)
                        .environment(profileStore)
                    }
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(28)
                }
            }
        }
        .background(Color.clear)
    }

    private func autoAnchorToLatestPeriodIfNeeded() {
        guard !didUserManuallyNavigatePeriod, !sessions.isEmpty else { return }
        let recommended = SwimPeriodEngine.recommendedAnchorDate(
            sessions: sessions,
            kind: periodKind,
            currentAnchor: periodAnchorDate
        )
        if abs(recommended.timeIntervalSince(periodAnchorDate)) > 60 {
            periodAnchorDate = recommended
        }
    }

    // MARK: - Minimal Apple Editorial Header

    private var editorialHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("LapPulse")
                        .font(.system(size: 31, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(.white)

                    if !storeManager.isPro {
                        Button(action: onShowPaywall) {
                            Text("PRO")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Color.white.opacity(0.08), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.93))
                    }
                }

                Button(action: onEditProfile) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(poolHex: profileStore.goal.accentHex))
                            .frame(width: 6, height: 6)
                        Text(headerSubtitleText)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.56))
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.32))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("hubProfileSummaryButton")
            }

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                Button {
                    PoolHaptics.impact(.light)
                    Task { await swimRepo.requestHealthKitAndSync() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(PoolPalette.abyssalCard)
                            .frame(width: 36, height: 36)
                            .overlay(Circle().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                        if swimRepo.isLoading {
                            ProgressView().tint(.white).controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))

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
                .accessibilityIdentifier("hubAddSwimButton")
            }
        }
    }

    private var headerSubtitleText: String {
        let poolLabel = unit.formatShortPoolLength(profileStore.poolLengthMeters)
        switch profileStore.goal {
        case .habit:
            let freq = String(format: NSLocalizedString("profile.sessions_per_week", comment: ""), profileStore.weeklySessions)
            return "\(profileStore.goal.localizedTitle) · \(freq) · \(poolLabel)"
        case .fitness:
            return "\(profileStore.goal.localizedTitle) · ~\(profileStore.skillLevel.estimatedCaloriesPerSession) kcal · \(poolLabel)"
        case .paceAndSwolf:
            return "\(poolLabel) · \(profileStore.favoriteStroke.localizedTitle) · SWOLF \(profileStore.targetSwolfLabel)"
        case .triathlon:
            let pace = "\(SwimFormatters.formatPace(profileStore.targetPaceSeconds(unit: unit)))\(unit.paceUnitLabel)"
            return "\(profileStore.goal.localizedTitle) · \(poolLabel) · \(pace)"
        }
    }

    // MARK: - Whisper-Subtle Inline Demo Link (Zero Clutter Banner)

    private var demoModeInlineBar: some View {
        Button {
            PoolHaptics.impact(.medium)
            Task { await swimRepo.requestHealthKitAndSync() }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(PoolPalette.aquaGlow)
                    .frame(width: 5, height: 5)
                Text(NSLocalizedString("hub.demo_banner", comment: ""))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.56))
                    .lineLimit(1)
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    Text(NSLocalizedString("hub.sync_now", comment: ""))
                        .font(.caption.weight(.semibold))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(.white.opacity(0.92))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
            )
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.98))
        .accessibilityIdentifier("hubDemoBanner")
    }

    // MARK: - Empty State

    private var emptyOnboardingCard: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(PoolPalette.abyssalElevated)
                    .frame(width: 72, height: 72)
                    .overlay(Circle().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                Image(systemName: "figure.pool.swim")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 6) {
                Text(NSLocalizedString("hub.welcome_title", comment: ""))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text(NSLocalizedString("hub.welcome_subtitle", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.58))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                if layoutConfig.prefersManualEntry {
                    Button {
                        PoolHaptics.impact(.medium)
                        onShowManualAdd()
                    } label: {
                        Label(NSLocalizedString("hub.log_first_swim", comment: ""), systemImage: "plus.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.97))
                } else {
                    Button {
                        PoolHaptics.impact(.medium)
                        Task { await swimRepo.requestHealthKitAndSync() }
                    } label: {
                        Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.97))
                }

                Button {
                    PoolHaptics.impact(.light)
                    withAnimation(PoolMotion.bouncy) {
                        swimRepo.useDemoData = true
                    }
                } label: {
                    Text(NSLocalizedString("hub.try_demo", comment: ""))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                        )
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.97))
                .accessibilityIdentifier("emptyTryDemoButton")

                if layoutConfig.prefersManualEntry {
                    Button {
                        PoolHaptics.impact(.light)
                        Task { await swimRepo.requestHealthKitAndSync() }
                    } label: {
                        Text(NSLocalizedString("hub.connect_health", comment: ""))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.56))
                            .padding(.top, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .poolCard(cornerRadius: 16, padding: 24)
        .padding(.top, 12)
    }

    // MARK: - Borderless Editorial Hero (Directly on Pure OLED Black — Zero Card-In-Card!)

    private var borderlessGoalHero: some View {
        let summary = periodSummary
        return VStack(alignment: .leading, spacing: 16) {
            // Period Granularity Switcher (Month / Quarter / Year) + Prev/Next History Navigator
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    ForEach(SwimHistoryPeriodKind.allCases) { kind in
                        let isSelected = periodKind == kind
                        Button {
                            guard periodKind != kind else { return }
                            PoolHaptics.selection()
                            withAnimation(PoolMotion.snappy) {
                                periodKind = kind
                            }
                            LapTelemetry.track("hub_period_changed", properties: ["period_kind": kind.rawValue])
                        } label: {
                            Text(kind.localizedShortTitle)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(isSelected ? PoolPalette.abyssalBase : .white.opacity(0.62))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(Color.white)
                                            .matchedGeometryEffect(id: "hubPeriodPill", in: periodNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("hubPeriod_\(kind.rawValue)")
                    }
                }
                .padding(2.5)
                .background(PoolPalette.abyssalCard, in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Button {
                        PoolHaptics.selection()
                        didUserManuallyNavigatePeriod = true
                        withAnimation(PoolMotion.snappy) {
                            periodAnchorDate = SwimPeriodEngine.steppedDate(from: periodAnchorDate, kind: periodKind, delta: -1)
                        }
                        LapTelemetry.track("hub_period_stepped", properties: ["period_kind": periodKind.rawValue, "direction": "prev"])
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white.opacity(0.78))
                            .frame(width: 26, height: 26)
                            .background(PoolPalette.abyssalCard, in: Circle())
                            .overlay(Circle().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.90))
                    .accessibilityIdentifier("hubPeriodPrevButton")

                    Button {
                        guard !summary.isCurrentPeriod else { return }
                        PoolHaptics.selection()
                        didUserManuallyNavigatePeriod = true
                        withAnimation(PoolMotion.snappy) {
                            periodAnchorDate = Date()
                        }
                    } label: {
                        Text(summary.title)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(summary.isCurrentPeriod ? .white.opacity(0.84) : PoolPalette.aquaGlow)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .frame(minWidth: 68)
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hubPeriodTitleLabel")

                    Button {
                        guard summary.canStepForward else { return }
                        PoolHaptics.selection()
                        didUserManuallyNavigatePeriod = true
                        withAnimation(PoolMotion.snappy) {
                            periodAnchorDate = SwimPeriodEngine.steppedDate(from: periodAnchorDate, kind: periodKind, delta: 1)
                        }
                        LapTelemetry.track("hub_period_stepped", properties: ["period_kind": periodKind.rawValue, "direction": "next"])
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(summary.canStepForward ? .white.opacity(0.78) : .white.opacity(0.20))
                            .frame(width: 26, height: 26)
                            .background(PoolPalette.abyssalCard, in: Circle())
                            .overlay(Circle().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.90))
                    .disabled(!summary.canStepForward)
                    .accessibilityIdentifier("hubPeriodNextButton")
                }
            }

            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(periodHeroHeaderLabel(summary: summary))
                            .font(.system(size: 11, weight: .semibold))
                            .textCase(.uppercase)
                            .tracking(1.4)
                            .foregroundStyle(.white.opacity(0.45))

                        if !summary.isCurrentPeriod {
                            Button {
                                PoolHaptics.selection()
                                didUserManuallyNavigatePeriod = true
                                withAnimation(PoolMotion.snappy) {
                                    periodAnchorDate = Date()
                                }
                            } label: {
                                Text(NSLocalizedString("period.back_to_current", comment: ""))
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(PoolPalette.aquaGlow)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(PoolPalette.aquaGlow.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("hubPeriodResetButton")
                        }
                    }

                    Text(unit.formatDistance(summary.totalDistanceMeters))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .tracking(-1.0)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)

                    // Whisper-clean inline metadata tailored by Swimmer Goal
                    heroInlineMetadataRow(summary: summary)
                        .padding(.top, 2)
                }

                Spacer(minLength: 4)

                // Precision Thin Instrument Ring (Zero Muddy Drop Shadow)
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.09), lineWidth: 5.5)
                        .frame(width: 78, height: 78)
                    Circle()
                        .trim(from: 0, to: ringAnimated ? summary.goalProgress : 0)
                        .stroke(
                            PoolPalette.aquaGlow,
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 78, height: 78)
                        .animation(PoolMotion.snappy, value: summary.goalProgress)
                    VStack(spacing: 1) {
                        Text("\(Int((summary.goalProgress * 100).rounded()))%")
                            .font(.subheadline.bold().monospacedDigit())
                            .contentTransition(.numericText())
                            .foregroundStyle(.white)
                        Text(NSLocalizedString("hub.goal_short", comment: ""))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.42))
                    }
                }
            }

            // Helpful 1-tap jump when current period has 0 swims but historical swims exist!
            if summary.sessionCount == 0, let latest = latestSession {
                Button {
                    PoolHaptics.impact(.light)
                    withAnimation(PoolMotion.snappy) {
                        periodAnchorDate = latest.startDate
                    }
                    LapTelemetry.track("hub_period_jump_latest", properties: ["period_kind": periodKind.rawValue])
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PoolPalette.aquaGlow)
                        Text(String(
                            format: NSLocalizedString("period.jump_latest_hint", comment: ""),
                            SwimPeriodEngine.periodTitle(for: periodKind, date: latest.startDate)
                        ))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(PoolPalette.aquaGlow.opacity(0.28), lineWidth: 0.6)
                    )
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.98))
                .accessibilityIdentifier("hubJumpToLatestPeriodButton")
            }

            // Hairline Progress Bar (Weekly bar on current month; Period goal bar on Quarter/Year/Historical)
            VStack(alignment: .leading, spacing: 7) {
                if summary.isCurrentPeriod && summary.kind == .month {
                    HStack {
                        Text(String(
                            format: NSLocalizedString("hub.weekly_goal_line", comment: ""),
                            unit.formatDistance(records.weeklyDistanceMeters),
                            unit.formatDistance(weeklyGoalMeters),
                            Int((weeklyProgress * 100).rounded())
                        ))
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.58))
                        Spacer()
                        Text(String(format: NSLocalizedString("hub.monthly_goal_tag", comment: ""), unit.formatDistance(monthlyGoalMeters)))
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.44))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(PoolPalette.aquaGlow)
                                .frame(width: max(6, geo.size.width * (ringAnimated ? weeklyProgress : 0)))
                        }
                    }
                    .frame(height: 3.5)
                } else {
                    HStack {
                        if summary.totalCaloriesKcal > 0 {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(PoolPalette.goldPR)
                                Text("\(Int(summary.totalCaloriesKcal.rounded())) kcal")
                                    .font(.caption.weight(.medium).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        } else {
                            Text(summary.title)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.54))
                        }
                        Spacer()
                        Text(String(format: NSLocalizedString("hub.monthly_goal_tag", comment: ""), unit.formatDistance(summary.goalMeters)))
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.44))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(PoolPalette.aquaGlow)
                                .frame(width: summary.totalDistanceMeters > 0 ? max(6, geo.size.width * summary.goalProgress) : 0)
                                .animation(PoolMotion.snappy, value: summary.goalProgress)
                        }
                    }
                    .frame(height: 3.5)
                }
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func heroInlineMetadataRow(summary: SwimPeriodSummary) -> some View {
        if summary.isCurrentPeriod && summary.kind == .month {
            switch profileStore.goal {
            case .habit:
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(PoolPalette.goldPR)
                        Text(String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    Text("·").foregroundStyle(.white.opacity(0.28))
                    Text(String(format: NSLocalizedString("period.sessions_count", comment: ""), summary.sessionCount))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color(poolHex: profileStore.goal.accentHex))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.84)

            case .fitness:
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(PoolPalette.goldPR)
                        Text("\(Int(summary.totalCaloriesKcal.rounded())) kcal")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.90))
                    }
                    if summary.totalActiveDurationSeconds > 0 {
                        Text("·").foregroundStyle(.white.opacity(0.28))
                        Text(SwimFormatters.formatDuration(summary.totalActiveDurationSeconds))
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.72))
                    } else {
                        Text("·").foregroundStyle(.white.opacity(0.28))
                        Text(String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak))
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.72))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.84)

            case .paceAndSwolf:
                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(PoolPalette.goldPR)
                        Text(String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.86))
                    }

                    if let swolf = records.bestSwolfOverall {
                        Text("·")
                            .foregroundStyle(.white.opacity(0.28))

                        Button {
                            PoolHaptics.impact(.light)
                            showingSwolfExplainer = true
                        } label: {
                            HStack(spacing: 4) {
                                Text("SWOLF \(swolf) ↓")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(PoolPalette.mintLane)
                                    .lineLimit(1)
                                Image(systemName: "info.circle")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.42))
                            }
                            .fixedSize(horizontal: true, vertical: false)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("hubSwolfButton")
                    }
                }

            case .triathlon:
                HStack(spacing: 8) {
                    if summary.sessionCount > 0 {
                        let avgDist = summary.totalDistanceMeters / Double(summary.sessionCount)
                        Text("\(String(format: NSLocalizedString("hub.avg_per_swim", comment: ""), unit.formatDistance(avgDist)))")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color(poolHex: profileStore.goal.accentHex))
                        if summary.totalActiveDurationSeconds > 0 {
                            Text("·").foregroundStyle(.white.opacity(0.28))
                            Text(SwimFormatters.formatDuration(summary.totalActiveDurationSeconds))
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.74))
                        }
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(PoolPalette.goldPR)
                            Text(String(format: NSLocalizedString("hub.week_streak", comment: ""), records.currentWeekStreak))
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.86))
                        }
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            }
        } else {
            HStack(spacing: 8) {
                Text(String(format: NSLocalizedString("period.sessions_count", comment: ""), summary.sessionCount))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.86))

                if profileStore.goal == .fitness && summary.totalCaloriesKcal > 0 {
                    Text("·").foregroundStyle(.white.opacity(0.28))
                    Text("\(Int(summary.totalCaloriesKcal.rounded())) kcal")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(PoolPalette.goldPR)
                } else if summary.totalActiveDurationSeconds > 0 {
                    Text("·").foregroundStyle(.white.opacity(0.28))
                    Text(SwimFormatters.formatDuration(summary.totalActiveDurationSeconds))
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.68))
                }

                if layoutConfig.showsSwolfInHeader, let avgSwolf = summary.averageSwolf {
                    Text("·").foregroundStyle(.white.opacity(0.28))
                    Text("SWOLF \(avgSwolf) ↓")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(PoolPalette.mintLane)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.80)
        }
    }

    private func periodHeroHeaderLabel(summary: SwimPeriodSummary) -> String {
        if summary.isCurrentPeriod && summary.kind == .month {
            return NSLocalizedString("hub.monthly_distance", comment: "")
        }
        return String(format: NSLocalizedString("period.volume_header", comment: ""), summary.title)
    }

    // MARK: - Latest Swim Debrief (Swiss 3-Column Hairline Layout — Zero Nested Colored Boxes!)

    private func latestSwimDebriefCard(session: SwimSession) -> some View {
        let m = metricsByID[session.id] ?? SwimAnalyticsEngine.analyze(session: session, allSessions: sessions)
        let isPR = records.prSessionIDs.contains(session.id)

        return Button {
            PoolHaptics.impact(.light)
            selectedDetailSessionID = session.id
        } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(m.primaryStroke.tintColor)
                        .frame(width: 7, height: 7)
                    Text(NSLocalizedString("hub.latest_swim", comment: ""))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    if isPR {
                        Text("PR")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(PoolPalette.goldPR)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(PoolPalette.goldPR.opacity(0.14), in: Capsule())
                    }
                    Spacer()
                    if let kcal = session.activeEnergyKcal, kcal > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(PoolPalette.goldPR)
                            Text("\(Int(kcal.rounded())) kcal")
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.64))
                        }
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.28))
                    }
                    Text(SwimFormatters.formatCompactDate(session.startDate))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.44))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.32))
                }

                // Swiss Horology 3-Column Open Tabular Strip — tailored to Swimmer Goal
                latestDebriefMetricStrip(session: session, metrics: m)

                if let insight = m.coachInsights.first {
                    Rectangle()
                        .fill(PoolPalette.hairlineSubtle)
                        .frame(height: 0.5)

                    HStack(alignment: .top, spacing: 10) {
                        Capsule()
                            .fill(Color(poolHex: insight.accentHex))
                            .frame(width: 2.5, height: 28)
                            .padding(.top, 2)
                        Text(insight.detail)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.68))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .poolCard()
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.985))
        .accessibilityIdentifier("hubLatestSwimCard")
    }

    @ViewBuilder
    private func latestDebriefMetricStrip(session: SwimSession, metrics m: SwimSessionMetrics) -> some View {
        switch profileStore.goal {
        case .habit:
            HStack(alignment: .top, spacing: 0) {
                editorialMetricColumn(
                    label: NSLocalizedString("metric.distance", comment: ""),
                    value: unit.formatDistance(m.totalDistanceMeters),
                    valueColor: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("metric.active_time", comment: ""),
                    value: SwimFormatters.formatDuration(m.activeDurationSeconds),
                    valueColor: PoolPalette.aquaGlow
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                if let kcal = session.activeEnergyKcal, kcal > 0 {
                    editorialMetricColumn(
                        label: NSLocalizedString("metric.calories", comment: ""),
                        value: "\(Int(kcal.rounded())) kcal",
                        valueColor: PoolPalette.goldPR
                    )
                } else {
                    editorialMetricColumn(
                        label: NSLocalizedString("metric.active_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                        valueColor: PoolPalette.mintLane
                    )
                }
            }

        case .fitness:
            HStack(alignment: .top, spacing: 0) {
                editorialMetricColumn(
                    label: NSLocalizedString("metric.calories", comment: ""),
                    value: session.activeEnergyKcal.flatMap { $0 > 0 ? "\(Int($0.rounded())) kcal" : nil } ?? "—",
                    valueColor: PoolPalette.goldPR
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("metric.active_time", comment: ""),
                    value: SwimFormatters.formatDuration(m.activeDurationSeconds),
                    valueColor: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                if let hr = session.averageHeartRate, hr > 0 {
                    editorialMetricColumn(
                        label: NSLocalizedString("metric.heart_rate", comment: ""),
                        value: "\(Int(hr.rounded())) bpm",
                        valueColor: Color(poolHex: "#FDA4AF")
                    )
                } else {
                    editorialMetricColumn(
                        label: NSLocalizedString("metric.distance", comment: ""),
                        value: unit.formatDistance(m.totalDistanceMeters),
                        valueColor: PoolPalette.aquaGlow
                    )
                }
            }

        case .paceAndSwolf:
            HStack(alignment: .top, spacing: 0) {
                editorialMetricColumn(
                    label: NSLocalizedString("metric.distance", comment: ""),
                    value: unit.formatDistance(m.totalDistanceMeters),
                    valueColor: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("metric.active_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                    valueColor: PoolPalette.aquaGlow
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("swolf.metric_label", comment: ""),
                    value: m.averageSwolf.map {
                        let s = SwolfSummary.evaluate(swolf: $0, poolLengthMeters: session.poolLengthMeters)
                        return "\(s.rawValue) · \(s.gradeLabel)"
                    } ?? "—",
                    valueColor: PoolPalette.mintLane
                )
            }

        case .triathlon:
            let totalElapsed = max(1, m.activeDurationSeconds + m.restDurationSeconds)
            let activeRatio = Int(((m.activeDurationSeconds / totalElapsed) * 100).rounded())
            HStack(alignment: .top, spacing: 0) {
                editorialMetricColumn(
                    label: NSLocalizedString("metric.distance", comment: ""),
                    value: unit.formatDistance(m.totalDistanceMeters),
                    valueColor: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("metric.active_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(m.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                    valueColor: PoolPalette.aquaGlow
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 34).padding(.horizontal, 10)
                editorialMetricColumn(
                    label: NSLocalizedString("metric.active_time", comment: ""),
                    value: m.restDurationSeconds > 0
                        ? "\(SwimFormatters.formatDuration(m.activeDurationSeconds)) · \(activeRatio)%"
                        : SwimFormatters.formatDuration(m.activeDurationSeconds),
                    valueColor: PoolPalette.mintLane
                )
            }
        }
    }

    private func editorialMetricColumn(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Period Volume Bar Trend (Synced with Month / Quarter / Year Selector!)

    private var monthlyBarTrendCard: some View {
        let summary = periodSummary
        let buckets = summary.buckets
        let labelByKey = Dictionary(uniqueKeysWithValues: buckets.map { ($0.id, $0.label) })
        let hasData = buckets.contains { $0.distanceMeters > 0 }

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(
                    summary.isCurrentPeriod && summary.kind == .month
                        ? NSLocalizedString("hub.recent_volume", comment: "")
                        : String(format: NSLocalizedString("period.chart_title", comment: ""), summary.title)
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                Spacer()
                Button(action: onSwitchToLog) {
                    HStack(spacing: 3) {
                        Text(NSLocalizedString("hub.see_all_swims", comment: ""))
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.52))
                }
                .buttonStyle(.plain)
            }

            if hasData {
                Chart(buckets) { pt in
                    BarMark(
                        x: .value("Period", pt.id),
                        y: .value("Distance", unit.convertMeters(pt.distanceMeters)),
                        width: buckets.count <= 4 ? .fixed(28) : (buckets.count >= 12 ? .ratio(0.62) : .ratio(0.52))
                    )
                    .foregroundStyle(pt.isHighlight ? PoolPalette.aquaGlow : Color.white.opacity(0.24))
                    .cornerRadius(4)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) {
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.white.opacity(0.07))
                        AxisValueLabel()
                            .foregroundStyle(Color.white.opacity(0.42))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: buckets.map(\.id)) { value in
                        if let key = value.as(String.self), let lbl = labelByKey[key] {
                            AxisValueLabel(lbl)
                                .foregroundStyle(Color.white.opacity(0.46))
                        }
                    }
                }
                .frame(height: 150)
                .animation(PoolMotion.snappy, value: summary.title)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.28))
                    Text(NSLocalizedString("period.no_swims_in_period", comment: ""))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.48))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 112)
            }
        }
        .poolCard()
    }
}
