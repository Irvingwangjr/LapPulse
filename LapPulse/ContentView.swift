import StoreKit
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo
    @Environment(SwimmerProfileStore.self) private var profileStore

    @Query(sort: \ManualSwimRecord.startDate, order: .reverse) private var manualRecords: [ManualSwimRecord]
    @Query private var overrides: [SwimWorkoutOverride]

    @AppStorage("swimUnitSystem") private var unitRaw: String = SwimUnitSystem.systemDefault.rawValue
    @AppStorage("monthlyGoalMeters") private var monthlyGoalMeters: Double = 12_000
    @AppStorage("weeklyGoalMeters") private var weeklyGoalMeters: Double = 3_000
    @AppStorage("hasCompletedSwimOnboarding") private var hasCompletedOnboarding: Bool = false

    @State private var selectedTab: PoolTab = .hub
    @State private var pagerState = PoolTabPagerState()
    @State private var showingPaywall = false
    @State private var paywallTrigger: String = "unknown"
    @State private var showingManualAdd = false
    @State private var showingOnboardingReplay = false
    @State private var showingFeedbackSheet = false
    @State private var feedbackOriginScreen: String = "pool_hub"
    @State private var reviewedSessionsCount = 0
    #if DEBUG
    @State private var qaOverlaySheet: String?
    #endif

    // Memoized analytics cache — recomputed ONLY when underlying workout data or unit changes (NEVER on 120Hz swipes!)
    @State private var cachedSessions: [SwimSession] = []
    @State private var cachedMetricsByID: [String: SwimSessionMetrics] = [:]
    @State private var cachedRecords: SwimPersonalRecords = .empty
    @State private var cachedHabitGrid: SwimHabitGridSnapshot = .empty

    private var unit: SwimUnitSystem {
        SwimUnitSystem(rawValue: unitRaw) ?? .systemDefault
    }

    private var dataFingerprint: String {
        let latestManual = manualRecords.first?.recordID ?? ""
        let latestOv = overrides.map(\.updatedAt.timeIntervalSince1970).max() ?? 0
        return "\(swimRepo.healthKitSessions.count)-\(swimRepo.useDemoData)-\(manualRecords.count)-\(latestManual)-\(overrides.count)-\(latestOv)-\(unitRaw)"
    }

    var body: some View {
        Group {
            if !hasCompletedOnboarding {
                SwimOnboardingView(
                    unitRaw: $unitRaw,
                    monthlyGoalMeters: $monthlyGoalMeters,
                    weeklyGoalMeters: $weeklyGoalMeters,
                    onComplete: {
                        LapTelemetry.track("onboarding_completed")
                        LapObservability.log("onboarding", level: .info, "Completed onboarding")
                        withAnimation(PoolMotion.bouncy) {
                            hasCompletedOnboarding = true
                        }
                    }
                )
                .environment(swimRepo)
                .environment(profileStore)
                .trackLapScreenDwell("onboarding")
                .transition(.opacity)
            } else {
                mainAppContent
                    .transition(.opacity)
            }
        }
        .animation(PoolMotion.gentle, value: hasCompletedOnboarding)
        .onAppear {
            #if DEBUG
            applyDebugLaunchOverrides()
            #endif
            LapDwellTracker.shared.onAppForegrounded()
            recomputeDerivedCache()
            #if DEBUG
            scheduleDebugOverlaySheetIfNeeded()
            #endif
        }
        .onChange(of: dataFingerprint) { _, _ in
            recomputeDerivedCache()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                LapDwellTracker.shared.onAppForegrounded()
            case .background:
                LapDwellTracker.shared.onAppBackgrounded()
            default:
                break
            }
        }
    }

    private var mainAppContent: some View {
        ZStack(alignment: .bottom) {
            PoolBackdrop(
                accent: selectedTab.accentColor,
                secondaryAccent: selectedTab.secondaryAccentColor
            )
            .animation(.easeInOut(duration: 0.35), value: selectedTab)

            TabView(selection: $selectedTab) {
                PoolHubView(
                    sessions: cachedSessions,
                    metricsByID: cachedMetricsByID,
                    habitGrid: cachedHabitGrid,
                    records: cachedRecords,
                    unit: unit,
                    monthlyGoalMeters: monthlyGoalMeters,
                    weeklyGoalMeters: weeklyGoalMeters,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        presentPaywall(trigger: tabScreenName(for: selectedTab))
                    },
                    onShowManualAdd: {
                        PoolHaptics.impact(.medium)
                        showingManualAdd = true
                    },
                    onSwitchToLog: {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.snappy) {
                            selectedTab = .log
                        }
                    },
                    onEditProfile: {
                        PoolHaptics.impact(.light)
                        showingOnboardingReplay = true
                    },
                    onSessionReviewed: handlePositiveMoment
                )
                .trackPoolTabProgress(index: PoolTab.hub.rawValue, in: "poolTabPager", pagerState: pagerState)
                .tag(PoolTab.hub)

                SwimLogListView(
                    sessions: cachedSessions,
                    metricsByID: cachedMetricsByID,
                    manualRecords: manualRecords,
                    records: cachedRecords,
                    unit: unit,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        presentPaywall(trigger: tabScreenName(for: selectedTab))
                    },
                    onShowManualAdd: {
                        PoolHaptics.impact(.medium)
                        showingManualAdd = true
                    },
                    onSessionReviewed: handlePositiveMoment
                )
                .trackPoolTabProgress(index: PoolTab.log.rawValue, in: "poolTabPager", pagerState: pagerState)
                .tag(PoolTab.log)

                RecordsAndTrendsView(
                    sessions: cachedSessions,
                    metricsByID: cachedMetricsByID,
                    records: cachedRecords,
                    unit: unit,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        presentPaywall(trigger: tabScreenName(for: selectedTab))
                    }
                )
                .trackPoolTabProgress(index: PoolTab.records.rawValue, in: "poolTabPager", pagerState: pagerState)
                .tag(PoolTab.records)

                SettingsView(
                    sessions: cachedSessions,
                    unitRaw: $unitRaw,
                    monthlyGoalMeters: $monthlyGoalMeters,
                    weeklyGoalMeters: $weeklyGoalMeters,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        presentPaywall(trigger: tabScreenName(for: selectedTab))
                    },
                    onReplayOnboarding: {
                        PoolHaptics.impact(.medium)
                        showingOnboardingReplay = true
                    },
                    onShowFeedback: {
                        presentFeedbackSheet(from: "settings")
                    }
                )
                .trackPoolTabProgress(index: PoolTab.settings.rawValue, in: "poolTabPager", pagerState: pagerState)
                .tag(PoolTab.settings)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .coordinateSpace(name: "poolTabPager")
            .ignoresSafeArea(.container, edges: .bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: selectedTab) { _, newTab in
                pagerState.progress = CGFloat(newTab.rawValue)
                LapDwellTracker.shared.switchRootTab(to: tabScreenName(for: newTab))
            }
            .onAppear {
                LapDwellTracker.shared.switchRootTab(to: tabScreenName(for: selectedTab))
            }

            if LapTelemetry.isBetaBuild && !LapTelemetry.isSuppressedForTesting && selectedTab != .settings {
                HStack {
                    Spacer()
                    BetaWishPillButton {
                        presentFeedbackSheet(from: tabScreenName(for: selectedTab))
                    }
                }
                .padding(.trailing, 18)
                .padding(.bottom, 78)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                .zIndex(9)
            }

            FloatingPoolTabBar(selectedTab: $selectedTab, pagerState: pagerState)
                .zIndex(10)

            if let syncMsg = swimRepo.syncFeedbackMessage {
                VStack {
                    Button {
                        withAnimation(PoolMotion.snappy) {
                            swimRepo.dismissSyncFeedback()
                        }
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: swimRepo.syncFeedbackIsPositive ? "checkmark.circle.fill" : "info.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(swimRepo.syncFeedbackIsPositive ? PoolPalette.mintLane : PoolPalette.aquaGlow)
                            Text(syncMsg)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(PoolPalette.abyssalElevated.opacity(0.96), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(PoolPalette.hairline, lineWidth: 0.7)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .animation(PoolMotion.snappy, value: swimRepo.syncFeedbackMessage)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .tint(PoolPalette.aquaGlow)
        .sheet(isPresented: $showingPaywall) {
            PaywallView()
                .environment(storeManager)
                .trackLapScreenDwell("paywall", properties: ["trigger": paywallTrigger])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingManualAdd) {
            ManualSwimFormView(unit: unit)
                .environment(swimRepo)
                .trackLapScreenDwell("manual_swim_form")
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingFeedbackSheet) {
            LapFeedbackSheet(originScreen: feedbackOriginScreen)
                .trackLapScreenDwell("feedback_sheet", properties: ["origin_screen": feedbackOriginScreen])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        #if DEBUG
        .sheet(isPresented: Binding(
            get: { qaOverlaySheet != nil },
            set: { if !$0 { qaOverlaySheet = nil } }
        )) {
            if let first = cachedSessions.first {
                let firstM = cachedMetricsByID[first.id] ?? SwimAnalyticsEngine.analyze(session: first, allSessions: cachedSessions)
                Group {
                    switch qaOverlaySheet {
                    case "detail":
                        NavigationStack {
                            SwimDetailView(
                                session: first,
                                allSessions: cachedSessions,
                                records: cachedRecords,
                                unit: unit,
                                onSessionReviewed: {}
                            )
                            .environment(storeManager)
                        }
                    case "lapfixer":
                        LapFixerSheet(session: first, unit: unit)
                    case "sharecard":
                        SwimShareCardSheet(
                            session: first,
                            metrics: firstM,
                            records: cachedRecords,
                            unit: unit,
                            isPR: cachedRecords.prSessionIDs.contains(first.id)
                        )
                    case "swolf":
                        SwolfExplainerSheet(highlightSwolf: firstM.averageSwolf, poolLengthMeters: first.poolLengthMeters)
                    default:
                        EmptyView()
                    }
                }
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
            }
        }
        #endif
        .fullScreenCover(isPresented: $showingOnboardingReplay) {
            SwimOnboardingView(
                unitRaw: $unitRaw,
                monthlyGoalMeters: $monthlyGoalMeters,
                weeklyGoalMeters: $weeklyGoalMeters,
                onComplete: {
                    showingOnboardingReplay = false
                    withAnimation(PoolMotion.snappy) {
                        selectedTab = .hub
                        pagerState.progress = 0
                    }
                }
            )
            .environment(swimRepo)
            .environment(profileStore)
        }
        .task {
            swimRepo.startObservingHealthKitWorkouts()
            await swimRepo.autoSyncIfEligible()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await swimRepo.autoSyncIfEligible() }
            }
        }
    }

    private func presentPaywall(trigger: String) {
        paywallTrigger = trigger
        LapTelemetry.track("paywall_shown", properties: ["trigger": trigger])
        LapObservability.log("paywall", level: .info, "Presented paywall", attributes: ["trigger": trigger])
        showingPaywall = true
    }

    private func presentFeedbackSheet(from origin: String) {
        feedbackOriginScreen = origin
        LapTelemetry.track("feedback_sheet_opened", properties: ["origin_screen": origin])
        LapObservability.log("feedback", level: .info, "Opened feedback sheet", attributes: ["origin_screen": origin])
        showingFeedbackSheet = true
    }

    private func tabScreenName(for tab: PoolTab) -> String {
        switch tab {
        case .hub: return "pool_hub"
        case .log: return "swim_log_list"
        case .records: return "records_trends"
        case .settings: return "settings"
        }
    }

    private func recomputeDerivedCache() {
        let resolved = swimRepo.combinedSessions(manualRecords: manualRecords, overrides: overrides)
        var metricsMap: [String: SwimSessionMetrics] = [:]
        metricsMap.reserveCapacity(resolved.count)
        for (idx, s) in resolved.enumerated() {
            // Compute coach insights only on the top 3 recent sessions for instant startup; detail view computes full insights on demand
            let ctx = idx < 3 ? resolved : []
            metricsMap[s.id] = SwimAnalyticsEngine.analyze(session: s, allSessions: ctx, unit: unit)
        }
        let recs = SwimAnalyticsEngine.computeRecords(sessions: resolved, unit: unit)
        let grid = SwimHabitGridBuilder.buildGrid(
            sessions: resolved,
            metricsByID: metricsMap,
            records: recs,
            unit: unit,
            weekCount: 17
        )
        cachedSessions = resolved
        cachedMetricsByID = metricsMap
        cachedRecords = recs
        cachedHabitGrid = grid
    }

    private func handlePositiveMoment() {
        reviewedSessionsCount += 1
        guard ReviewPrompter.consumeIfEligible(itemCount: reviewedSessionsCount) else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            requestReview()
        }
    }

    #if DEBUG
    private func applyDebugLaunchOverrides() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-qaResetState") {
            try? modelContext.delete(model: ManualSwimRecord.self)
            try? modelContext.delete(model: SwimWorkoutOverride.self)
            try? modelContext.save()
        }
        guard let idx = args.firstIndex(of: "-qaScreen"), idx + 1 < args.count else { return }
        let target = args[idx + 1]
        swimRepo.useDemoData = true
        switch target {
        case "splash":
            hasCompletedOnboarding = false
        case "empty":
            hasCompletedOnboarding = true
            swimRepo.useDemoData = false
            selectedTab = .hub
            pagerState.progress = 0
        case "hub":
            hasCompletedOnboarding = true
            selectedTab = .hub
            pagerState.progress = 0
        case "log":
            hasCompletedOnboarding = true
            selectedTab = .log
            pagerState.progress = 1
        case "records":
            hasCompletedOnboarding = true
            selectedTab = .records
            pagerState.progress = 2
        case "settings":
            hasCompletedOnboarding = true
            selectedTab = .settings
            pagerState.progress = 3
        case "manual":
            hasCompletedOnboarding = true
            selectedTab = .hub
            pagerState.progress = 0
        case "paywall":
            hasCompletedOnboarding = true
            selectedTab = .hub
            pagerState.progress = 0
        case "detail", "lapfixer", "sharecard", "swolf":
            hasCompletedOnboarding = true
            selectedTab = .hub
            pagerState.progress = 0
        default:
            break
        }
    }

    private func scheduleDebugOverlaySheetIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-qaScreen"), idx + 1 < args.count else { return }
        let target = args[idx + 1]
        guard ["manual", "paywall", "detail", "lapfixer", "sharecard", "swolf"].contains(target) else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if cachedSessions.isEmpty {
                recomputeDerivedCache()
            }
            switch target {
            case "manual":
                showingManualAdd = true
            case "paywall":
                showingPaywall = true
            default:
                qaOverlaySheet = target
            }
        }
    }
    #endif
}
