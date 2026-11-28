import StoreKit
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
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
    @State private var pageProgress: CGFloat = 0
    @State private var showingPaywall = false
    @State private var showingManualAdd = false
    @State private var showingOnboardingReplay = false
    @State private var reviewedSessionsCount = 0

    private var unit: SwimUnitSystem {
        SwimUnitSystem(rawValue: unitRaw) ?? .systemDefault
    }

    private var sessions: [SwimSession] {
        swimRepo.combinedSessions(manualRecords: manualRecords, overrides: overrides)
    }

    private var records: SwimPersonalRecords {
        SwimAnalyticsEngine.computeRecords(sessions: sessions, unit: unit)
    }

    var body: some View {
        Group {
            if !hasCompletedOnboarding {
                SwimOnboardingView(
                    unitRaw: $unitRaw,
                    monthlyGoalMeters: $monthlyGoalMeters,
                    weeklyGoalMeters: $weeklyGoalMeters,
                    onComplete: {
                        withAnimation(PoolMotion.bouncy) {
                            hasCompletedOnboarding = true
                        }
                    }
                )
                .environment(swimRepo)
                .environment(profileStore)
                .transition(.opacity.combined(with: .scale(scale: 1.03)))
            } else {
                mainAppContent
                    .transition(.opacity)
            }
        }
        .animation(PoolMotion.gentle, value: hasCompletedOnboarding)
    }

    private var mainAppContent: some View {
        ZStack(alignment: .bottom) {
            PoolBackdrop(
                accent: selectedTab.accentColor,
                secondaryAccent: selectedTab.secondaryAccentColor
            )
            .animation(.easeInOut(duration: 0.45), value: selectedTab)

            TabView(selection: $selectedTab) {
                PoolHubView(
                    sessions: sessions,
                    records: records,
                    unit: unit,
                    monthlyGoalMeters: monthlyGoalMeters,
                    weeklyGoalMeters: weeklyGoalMeters,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        showingPaywall = true
                    },
                    onShowManualAdd: {
                        PoolHaptics.impact(.medium)
                        showingManualAdd = true
                    },
                    onSwitchToLog: {
                        PoolHaptics.selection()
                        withAnimation(PoolMotion.bouncy) {
                            selectedTab = .log
                        }
                    },
                    onEditProfile: {
                        PoolHaptics.impact(.light)
                        showingOnboardingReplay = true
                    },
                    onSessionReviewed: handlePositiveMoment
                )
                .trackPoolTabProgress(index: PoolTab.hub.rawValue, in: "poolTabPager") {
                    pageProgress = $0
                }
                .tag(PoolTab.hub)

                SwimLogListView(
                    sessions: sessions,
                    manualRecords: manualRecords,
                    records: records,
                    unit: unit,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        showingPaywall = true
                    },
                    onShowManualAdd: {
                        PoolHaptics.impact(.medium)
                        showingManualAdd = true
                    },
                    onSessionReviewed: handlePositiveMoment
                )
                .trackPoolTabProgress(index: PoolTab.log.rawValue, in: "poolTabPager") {
                    pageProgress = $0
                }
                .tag(PoolTab.log)

                RecordsAndTrendsView(
                    sessions: sessions,
                    records: records,
                    unit: unit,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        showingPaywall = true
                    }
                )
                .trackPoolTabProgress(index: PoolTab.records.rawValue, in: "poolTabPager") {
                    pageProgress = $0
                }
                .tag(PoolTab.records)

                SettingsView(
                    sessions: sessions,
                    unitRaw: $unitRaw,
                    monthlyGoalMeters: $monthlyGoalMeters,
                    weeklyGoalMeters: $weeklyGoalMeters,
                    onShowPaywall: {
                        PoolHaptics.impact(.light)
                        showingPaywall = true
                    },
                    onReplayOnboarding: {
                        PoolHaptics.impact(.medium)
                        showingOnboardingReplay = true
                    }
                )
                .trackPoolTabProgress(index: PoolTab.settings.rawValue, in: "poolTabPager") {
                    pageProgress = $0
                }
                .tag(PoolTab.settings)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .coordinateSpace(name: "poolTabPager")
            .ignoresSafeArea(.container, edges: .bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: selectedTab) { _, newTab in
                withAnimation(PoolMotion.bouncy) {
                    pageProgress = CGFloat(newTab.rawValue)
                }
            }

            FloatingPoolTabBar(selectedTab: $selectedTab, pageProgress: pageProgress)
                .zIndex(10)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .tint(PoolPalette.aquaGlow)
        .sheet(isPresented: $showingPaywall) {
            PaywallView()
                .environment(storeManager)
        }
        .sheet(isPresented: $showingManualAdd) {
            ManualSwimFormView(unit: unit)
        }
        .fullScreenCover(isPresented: $showingOnboardingReplay) {
            SwimOnboardingView(
                unitRaw: $unitRaw,
                monthlyGoalMeters: $monthlyGoalMeters,
                weeklyGoalMeters: $weeklyGoalMeters,
                onComplete: {
                    showingOnboardingReplay = false
                }
            )
            .environment(swimRepo)
            .environment(profileStore)
        }
        .task {
            if swimRepo.isHealthDataAvailable && swimRepo.healthKitSessions.isEmpty && !swimRepo.useDemoData {
                await swimRepo.fetchHealthKitSwims()
            }
        }
    }

    private func handlePositiveMoment() {
        reviewedSessionsCount += 1
        guard ReviewPrompter.consumeIfEligible(itemCount: reviewedSessionsCount) else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            requestReview()
        }
    }
}
