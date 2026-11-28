import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo

    let sessions: [SwimSession]
    @Binding var unitRaw: String
    @Binding var monthlyGoalMeters: Double
    @Binding var weeklyGoalMeters: Double
    let onShowPaywall: () -> Void

    @State private var showingManageSubscriptions = false
    @State private var csvURL: URL?

    private var unit: SwimUnitSystem {
        SwimUnitSystem(rawValue: unitRaw) ?? .systemDefault
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                Form {
                    Section {
                        if storeManager.isPro {
                            HStack {
                                Label(
                                    storeManager.isLifetimePro
                                        ? NSLocalizedString("settings.pro_lifetime_active", comment: "")
                                        : NSLocalizedString("settings.pro_active", comment: ""),
                                    systemImage: "checkmark.seal.fill"
                                )
                                .font(.headline)
                                .foregroundStyle(PoolPalette.mintLane)
                                Spacer()
                                Text(
                                    storeManager.isLifetimePro
                                        ? NSLocalizedString("settings.pro_badge_lifetime", comment: "")
                                        : NSLocalizedString("settings.pro_badge_active", comment: "")
                                )
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(PoolPalette.mintLane.opacity(0.16), in: Capsule())
                                .foregroundStyle(PoolPalette.mintLane)
                            }
                            if storeManager.hasActiveSubscription {
                                Button(NSLocalizedString("settings.manage_subscription", comment: "")) {
                                    showingManageSubscriptions = true
                                }
                            }
                        } else {
                            Button(action: onShowPaywall) {
                                HStack {
                                    Image(systemName: "crown.fill")
                                        .foregroundStyle(PoolPalette.goldPR)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(NSLocalizedString("settings.upgrade_pro", comment: ""))
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Text(NSLocalizedString("settings.pro_subtitle", comment: ""))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }

                    Section(NSLocalizedString("settings.data_source", comment: "")) {
                        Button {
                            Task { await swimRepo.requestHealthKitAndSync() }
                        } label: {
                            HStack {
                                Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                                Spacer()
                                if swimRepo.isLoading {
                                    ProgressView()
                                } else {
                                    Text("\(swimRepo.healthKitSessions.count)")
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        Toggle(
                            NSLocalizedString("settings.demo_mode", comment: ""),
                            isOn: Binding(
                                get: { swimRepo.useDemoData },
                                set: { swimRepo.useDemoData = $0 }
                            )
                        )
                    }

                    Section(NSLocalizedString("settings.preferences", comment: "")) {
                        Picker(NSLocalizedString("settings.unit_system", comment: ""), selection: $unitRaw) {
                            ForEach(SwimUnitSystem.allCases) { u in
                                Text(u.localizedTitle).tag(u.rawValue)
                            }
                        }

                        Picker(NSLocalizedString("settings.weekly_goal", comment: ""), selection: $weeklyGoalMeters) {
                            Text(unit.formatDistance(1_000)).tag(1_000.0)
                            Text(unit.formatDistance(2_500)).tag(2_500.0)
                            Text(unit.formatDistance(4_000)).tag(4_000.0)
                            Text(unit.formatDistance(6_000)).tag(6_000.0)
                            Text(unit.formatDistance(10_000)).tag(10_000.0)
                        }

                        Picker(NSLocalizedString("settings.monthly_goal", comment: ""), selection: $monthlyGoalMeters) {
                            Text(unit.formatDistance(5_000)).tag(5_000.0)
                            Text(unit.formatDistance(10_000)).tag(10_000.0)
                            Text(unit.formatDistance(15_000)).tag(15_000.0)
                            Text(unit.formatDistance(25_000)).tag(25_000.0)
                            Text(unit.formatDistance(40_000)).tag(40_000.0)
                        }
                    }

                    Section(NSLocalizedString("settings.export_section", comment: "")) {
                        if storeManager.isPro {
                            if let csvURL {
                                ShareLink(item: csvURL) {
                                    Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "square.and.arrow.up")
                                }
                            }
                        } else {
                            Button(action: onShowPaywall) {
                                HStack {
                                    Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "lock.fill")
                                    Spacer()
                                    Text("Pro").font(.caption.bold()).foregroundStyle(PoolPalette.poolBlue)
                                }
                            }
                        }
                    }

                    Section(NSLocalizedString("settings.legal", comment: "")) {
                        Link(NSLocalizedString("settings.privacy", comment: ""), destination: AppConfig.privacyPolicyURL)
                        Link(NSLocalizedString("settings.terms", comment: ""), destination: AppConfig.termsOfServiceURL)
                        Link(NSLocalizedString("settings.support", comment: ""), destination: AppConfig.supportURL)
                    }

                    Section {
                        Text(NSLocalizedString("settings.privacy_footer", comment: ""))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(NSLocalizedString("tab.settings", comment: ""))
            .manageSubscriptionsSheet(isPresented: $showingManageSubscriptions)
            .task(id: "\(sessions.count)-\(unitRaw)") {
                csvURL = SwimCSVExporter.exportURL(sessions: sessions, unit: unit)
            }
        }
    }
}
