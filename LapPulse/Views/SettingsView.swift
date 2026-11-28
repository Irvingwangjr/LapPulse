import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(StoreManager.self) private var storeManager
    @Environment(SwimRepository.self) private var swimRepo
    @Environment(SwimmerProfileStore.self) private var profileStore

    let sessions: [SwimSession]
    @Binding var unitRaw: String
    @Binding var monthlyGoalMeters: Double
    @Binding var weeklyGoalMeters: Double
    let onShowPaywall: () -> Void
    let onReplayOnboarding: () -> Void

    @State private var showingManageSubscriptions = false
    @State private var csvURL: URL?

    private var unit: SwimUnitSystem {
        SwimUnitSystem(rawValue: unitRaw) ?? .systemDefault
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    headerBar
                    swimmerBlueprintCard.poolScrollMotion()
                    proStatusCard.poolScrollMotion()
                    healthSourceCard.poolScrollMotion()
                    poolPreferencesCard.poolScrollMotion()
                    exportCard.poolScrollMotion()
                    legalCard.poolScrollMotion()

                    Text(NSLocalizedString("settings.privacy_footer", comment: ""))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 106)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .manageSubscriptionsSheet(isPresented: $showingManageSubscriptions)
            .task(id: "\(sessions.count)-\(unitRaw)") {
                csvURL = SwimCSVExporter.exportURL(sessions: sessions, unit: unit)
            }
        }
        .background(Color.clear)
    }

    private var headerBar: some View {
        HStack {
            Text(NSLocalizedString("tab.settings", comment: ""))
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
        }
    }

    // MARK: - Swimmer Profile Blueprint Card (Cal AI Style)

    private var swimmerBlueprintCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(PoolPalette.aquaGlow.opacity(0.20))
                            .frame(width: 40, height: 40)
                        Image(systemName: profileStore.favoriteStroke.sfSymbol)
                            .font(.headline.bold())
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(NSLocalizedString("settings.profile_title", comment: ""))
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                        Text("\(profileStore.device.localizedTitle) · \(profileStore.skillLevel.localizedTitle)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.62))
                    }
                }
                Spacer()
            }

            HStack(spacing: 8) {
                profilePill(label: NSLocalizedString("onboarding.target_pace", comment: ""), value: "\(SwimFormatters.formatPace(profileStore.targetPaceSeconds(unit: unit)))\(unit.paceUnitLabel)", color: PoolPalette.poolBlue)
                profilePill(label: NSLocalizedString("onboarding.target_swolf", comment: ""), value: profileStore.targetSwolfLabel, color: PoolPalette.mintLane)
                profilePill(label: NSLocalizedString("onboarding.home_pool_label", comment: ""), value: unit.formatShortPoolLength(profileStore.poolLengthMeters), color: PoolPalette.aquaGlow)
            }

            Button(action: onReplayOnboarding) {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                    Text(NSLocalizedString("settings.replay_onboarding", comment: ""))
                        .font(.subheadline.bold())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                )
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.96))
        }
        .poolCard()
    }

    private func profilePill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Pro Card

    private var proStatusCard: some View {
        Group {
            if storeManager.isPro {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(
                            storeManager.isLifetimePro
                                ? NSLocalizedString("settings.pro_lifetime_active", comment: "")
                                : NSLocalizedString("settings.pro_active", comment: ""),
                            systemImage: "checkmark.seal.fill"
                        )
                        .font(.headline.bold())
                        .foregroundStyle(PoolPalette.mintLane)
                        Spacer()
                        Text(
                            storeManager.isLifetimePro
                                ? NSLocalizedString("settings.pro_badge_lifetime", comment: "")
                                : NSLocalizedString("settings.pro_badge_active", comment: "")
                        )
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(PoolPalette.mintLane.opacity(0.18), in: Capsule())
                        .foregroundStyle(PoolPalette.mintLane)
                    }
                    if storeManager.hasActiveSubscription {
                        Button(NSLocalizedString("settings.manage_subscription", comment: "")) {
                            PoolHaptics.impact(.light)
                            showingManageSubscriptions = true
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PoolPalette.aquaGlow)
                    }
                }
                .poolCard()
            } else {
                Button(action: onShowPaywall) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(PoolPalette.goldPR.opacity(0.22))
                                .frame(width: 46, height: 46)
                            Image(systemName: "crown.fill")
                                .font(.title3.bold())
                                .foregroundStyle(PoolPalette.goldPR)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(NSLocalizedString("settings.upgrade_pro", comment: ""))
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                            Text(NSLocalizedString("settings.pro_subtitle", comment: ""))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.68))
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .poolCard()
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.97))
            }
        }
    }

    // MARK: - Apple Watch & Health Data Card

    private var healthSourceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("settings.data_source", comment: ""))
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)

            Button {
                PoolHaptics.impact(.medium)
                Task { await swimRepo.requestHealthKitAndSync() }
            } label: {
                HStack {
                    Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    if swimRepo.isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("\(swimRepo.healthKitSessions.count)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(PoolPalette.aquaGlow)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(PoolPalette.aquaGlow.opacity(0.16), in: Capsule())
                    }
                }
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.98))

            Divider().overlay(Color.white.opacity(0.10))

            Toggle(
                isOn: Binding(
                    get: { swimRepo.useDemoData },
                    set: {
                        PoolHaptics.selection()
                        swimRepo.useDemoData = $0
                    }
                )
            ) {
                Text(NSLocalizedString("settings.demo_mode", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
            }
            .tint(PoolPalette.aquaGlow)
        }
        .poolCard()
    }

    // MARK: - Pool Preferences Card

    private var poolPreferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("settings.preferences", comment: ""))
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)

            HStack {
                Text(NSLocalizedString("settings.unit_system", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Picker("", selection: $unitRaw) {
                    ForEach(SwimUnitSystem.allCases) { u in
                        Text(u.localizedTitle).tag(u.rawValue)
                    }
                }
                .labelsHidden()
                .tint(PoolPalette.aquaGlow)
                .onChange(of: unitRaw) { _, _ in PoolHaptics.selection() }
            }

            Divider().overlay(Color.white.opacity(0.10))

            HStack {
                Text(NSLocalizedString("settings.weekly_goal", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Picker("", selection: $weeklyGoalMeters) {
                    Text(unit.formatDistance(1_000)).tag(1_000.0)
                    Text(unit.formatDistance(2_500)).tag(2_500.0)
                    Text(unit.formatDistance(3_000)).tag(3_000.0)
                    Text(unit.formatDistance(4_000)).tag(4_000.0)
                    Text(unit.formatDistance(6_000)).tag(6_000.0)
                    Text(unit.formatDistance(10_000)).tag(10_000.0)
                }
                .labelsHidden()
                .tint(PoolPalette.aquaGlow)
                .onChange(of: weeklyGoalMeters) { _, _ in PoolHaptics.selection() }
            }

            Divider().overlay(Color.white.opacity(0.10))

            HStack {
                Text(NSLocalizedString("settings.monthly_goal", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Picker("", selection: $monthlyGoalMeters) {
                    Text(unit.formatDistance(5_000)).tag(5_000.0)
                    Text(unit.formatDistance(10_000)).tag(10_000.0)
                    Text(unit.formatDistance(12_000)).tag(12_000.0)
                    Text(unit.formatDistance(15_000)).tag(15_000.0)
                    Text(unit.formatDistance(20_000)).tag(20_000.0)
                    Text(unit.formatDistance(25_000)).tag(25_000.0)
                    Text(unit.formatDistance(40_000)).tag(40_000.0)
                }
                .labelsHidden()
                .tint(PoolPalette.aquaGlow)
                .onChange(of: monthlyGoalMeters) { _, _ in PoolHaptics.selection() }
            }
        }
        .poolCard()
    }

    // MARK: - Export Card

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("settings.export_section", comment: ""))
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)

            if storeManager.isPro {
                if let csvURL {
                    ShareLink(item: csvURL) {
                        HStack {
                            Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(PoolPalette.aquaGlow)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.4))
                        }
                    }
                }
            } else {
                Button(action: onShowPaywall) {
                    HStack {
                        Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "lock.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Text("PRO")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(PoolPalette.poolBlue.opacity(0.24), in: Capsule())
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.98))
            }
        }
        .poolCard()
    }

    // MARK: - Legal Card

    private var legalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("settings.legal", comment: ""))
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)

            linkRow(title: NSLocalizedString("settings.privacy", comment: ""), url: AppConfig.privacyPolicyURL)
            Divider().overlay(Color.white.opacity(0.10))
            linkRow(title: NSLocalizedString("settings.terms", comment: ""), url: AppConfig.termsOfServiceURL)
            Divider().overlay(Color.white.opacity(0.10))
            linkRow(title: NSLocalizedString("settings.support", comment: ""), url: AppConfig.supportURL)
        }
        .poolCard()
    }

    private func linkRow(title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
    }
}
