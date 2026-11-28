import StoreKit
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo

    @Query(sort: \ManualSwimRecord.startDate, order: .reverse) private var manualRecords: [ManualSwimRecord]
    @Query private var overrides: [SwimWorkoutOverride]

    @AppStorage("swimUnitSystem") private var unitRaw: String = SwimUnitSystem.systemDefault.rawValue
    @AppStorage("monthlyGoalMeters") private var monthlyGoalMeters: Double = 10_000
    @AppStorage("weeklyGoalMeters") private var weeklyGoalMeters: Double = 2_500

    @State private var selectedTab = 0
    @State private var showingPaywall = false
    @State private var showingManualAdd = false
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
        TabView(selection: $selectedTab) {
            PoolHubView(
                sessions: sessions,
                records: records,
                unit: unit,
                monthlyGoalMeters: monthlyGoalMeters,
                weeklyGoalMeters: weeklyGoalMeters,
                onShowPaywall: { showingPaywall = true },
                onShowManualAdd: { showingManualAdd = true },
                onSwitchToLog: { selectedTab = 1 },
                onSessionReviewed: handlePositiveMoment
            )
            .tabItem {
                Label(NSLocalizedString("tab.hub", comment: ""), systemImage: "figure.pool.swim")
            }
            .tag(0)

            SwimLogListView(
                sessions: sessions,
                records: records,
                unit: unit,
                onShowPaywall: { showingPaywall = true },
                onShowManualAdd: { showingManualAdd = true },
                onSessionReviewed: handlePositiveMoment
            )
            .tabItem {
                Label(NSLocalizedString("tab.log", comment: ""), systemImage: "list.bullet.rectangle.portrait")
            }
            .tag(1)

            RecordsAndTrendsView(
                sessions: sessions,
                records: records,
                unit: unit,
                onShowPaywall: { showingPaywall = true }
            )
            .tabItem {
                Label(NSLocalizedString("tab.records", comment: ""), systemImage: "trophy.fill")
            }
            .tag(2)

            SettingsView(
                sessions: sessions,
                unitRaw: $unitRaw,
                monthlyGoalMeters: $monthlyGoalMeters,
                weeklyGoalMeters: $weeklyGoalMeters,
                onShowPaywall: { showingPaywall = true }
            )
            .tabItem {
                Label(NSLocalizedString("tab.settings", comment: ""), systemImage: "gearshape.fill")
            }
            .tag(3)
        }
        .tint(PoolPalette.poolBlue)
        .sheet(isPresented: $showingPaywall) {
            PaywallView()
                .environment(storeManager)
        }
        .sheet(isPresented: $showingManualAdd) {
            ManualSwimFormView(unit: unit)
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
