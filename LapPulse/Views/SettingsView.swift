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
    let onShowFeedback: () -> Void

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
                    swimmerBlueprintCard
                    proStatusCard
                    healthSourceCard
                    poolPreferencesCard
                    exportCard
                    betaCoCreationCard
                    legalCard

                    Text(NSLocalizedString("settings.privacy_footer", comment: ""))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.38))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 18)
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
                .font(.system(size: 31, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(.white)
            Spacer()
        }
    }

    // MARK: - Swimmer Profile Blueprint (Live Goal Customizer + 3-Column Strip)

    private var swimmerBlueprintCard: some View {
        let layout = profileStore.layoutConfig
        return VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(NSLocalizedString("settings.profile_title", comment: ""))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("\(profileStore.device.localizedTitle) · \(profileStore.skillLevel.localizedTitle)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.50))
                }
                Spacer()
                Image(systemName: profileStore.favoriteStroke.sfSymbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PoolPalette.aquaGlow)
            }

            // Live 2×2 Primary Goal Switcher (Immediately Adapts Pool Hub & Detail Layout!)
            VStack(alignment: .leading, spacing: 8) {
                Text(NSLocalizedString("settings.dashboard_focus", comment: ""))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.46))

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(SwimPrimaryGoal.allCases) { goal in
                        let isSelected = profileStore.goal == goal
                        let accent = Color(poolHex: goal.accentHex)
                        Button {
                            guard profileStore.goal != goal else { return }
                            PoolHaptics.selection()
                            withAnimation(PoolMotion.snappy) {
                                profileStore.goal = goal
                            }
                            LapTelemetry.track("profile_goal_changed", properties: ["goal": goal.rawValue])
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: goal.icon)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(isSelected ? accent : .white.opacity(0.46))
                                Text(goal.localizedTitle)
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.84)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? accent.opacity(0.14) : Color.white.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? accent.opacity(0.55) : PoolPalette.hairlineSubtle, lineWidth: isSelected ? 0.9 : 0.5)
                            )
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.96))
                        .accessibilityIdentifier("settingsGoal_\(goal.rawValue)")
                    }
                }

                Text(layout.localizedCustomizationSummary)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.54))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            // Quick inline Level & Device Menus (No Need to Replay Full Wizard)
            HStack(spacing: 10) {
                Menu {
                    ForEach(SwimSkillLevel.allCases) { level in
                        Button {
                            PoolHaptics.selection()
                            profileStore.skillLevel = level
                        } label: {
                            if profileStore.skillLevel == level {
                                Label(level.localizedTitle, systemImage: "checkmark")
                            } else {
                                Text(level.localizedTitle)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: profileStore.skillLevel.icon)
                            .font(.caption2)
                            .foregroundStyle(PoolPalette.aquaGlow)
                        Text(profileStore.skillLevel.localizedTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.36))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(PoolPalette.hairlineSubtle, lineWidth: 0.5))
                }
                .accessibilityIdentifier("settingsSkillLevelMenu")

                Menu {
                    ForEach(SwimDeviceSource.allCases) { src in
                        Button {
                            PoolHaptics.selection()
                            profileStore.device = src
                        } label: {
                            if profileStore.device == src {
                                Label(src.localizedTitle, systemImage: "checkmark")
                            } else {
                                Text(src.localizedTitle)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: profileStore.device.icon)
                            .font(.caption2)
                            .foregroundStyle(Color(poolHex: profileStore.device.accentHex))
                        Text(profileStore.device.localizedTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.36))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(PoolPalette.hairlineSubtle, lineWidth: 0.5))
                }
                .accessibilityIdentifier("settingsDeviceMenu")
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            HStack(spacing: 0) {
                blueprintColumn(
                    label: NSLocalizedString("onboarding.target_pace", comment: ""),
                    value: "\(SwimFormatters.formatPace(profileStore.targetPaceSeconds(unit: unit)))\(unit.paceUnitLabel)",
                    color: .white
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                blueprintColumn(
                    label: NSLocalizedString("onboarding.target_swolf", comment: ""),
                    value: profileStore.targetSwolfLabel,
                    color: PoolPalette.mintLane
                )
                Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                blueprintColumn(
                    label: NSLocalizedString("onboarding.home_pool_label", comment: ""),
                    value: unit.formatShortPoolLength(profileStore.poolLengthMeters),
                    color: PoolPalette.aquaGlow
                )
            }

            Button(action: onReplayOnboarding) {
                HStack(spacing: 7) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.caption.weight(.semibold))
                    Text(NSLocalizedString("settings.replay_onboarding", comment: ""))
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white.opacity(0.88))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                )
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.97))
        }
        .poolCard()
    }

    private func blueprintColumn(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PoolPalette.mintLane)
                        Spacer()
                        Text(
                            storeManager.isLifetimePro
                                ? NSLocalizedString("settings.pro_badge_lifetime", comment: "")
                                : NSLocalizedString("settings.pro_badge_active", comment: "")
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PoolPalette.mintLane)
                    }
                    if storeManager.hasActiveSubscription {
                        Button(NSLocalizedString("settings.manage_subscription", comment: "")) {
                            PoolHaptics.impact(.light)
                            showingManageSubscriptions = true
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.78))
                    }
                }
                .poolCard()
            } else {
                Button(action: onShowPaywall) {
                    HStack(spacing: 12) {
                        Image(systemName: "crown.fill")
                            .font(.subheadline)
                            .foregroundStyle(PoolPalette.goldPR)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(NSLocalizedString("settings.upgrade_pro", comment: ""))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(NSLocalizedString("settings.pro_subtitle", comment: ""))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.52))
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                    .poolCard()
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.98))
            }
        }
    }

    // MARK: - Apple Watch & Health Data Card

    private var healthSourceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("settings.data_source", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.46))
                .textCase(.uppercase)

            Button {
                PoolHaptics.impact(.medium)
                Task { await swimRepo.requestHealthKitAndSync() }
            } label: {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(NSLocalizedString("hub.connect_health", comment: ""), systemImage: "heart.text.square.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                        if let lastSync = swimRepo.lastSyncedAt {
                            Text(String(
                                format: NSLocalizedString("settings.health_last_sync", comment: ""),
                                lastSync.formatted(.relative(presentation: .named))
                            ))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.46))
                        }
                    }
                    Spacer()
                    if swimRepo.isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("\(swimRepo.healthKitSessions.count)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.60))
                    }
                }
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.98))
            .accessibilityIdentifier("settingsSyncHealthButton")

            Text(NSLocalizedString("settings.health_sync_hint", comment: ""))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.44))
                .fixedSize(horizontal: false, vertical: true)

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            Toggle(
                isOn: Binding(
                    get: { swimRepo.useDemoData },
                    set: {
                        PoolHaptics.selection()
                        swimRepo.useDemoData = $0
                        LapTelemetry.track("demo_mode_toggled", properties: ["enabled": $0])
                        LapObservability.log("settings", level: .info, "Demo mode toggled", attributes: ["enabled": String($0)])
                    }
                )
            ) {
                Text(NSLocalizedString("settings.demo_mode", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
            }
            .tint(PoolPalette.aquaGlow)
            .accessibilityIdentifier("settingsDemoModeToggle")
        }
        .poolCard()
    }

    // MARK: - Pool Preferences Card

    private var poolPreferencesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(NSLocalizedString("settings.preferences", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.46))
                .textCase(.uppercase)

            VStack(alignment: .leading, spacing: 8) {
                Text(NSLocalizedString("settings.unit_system", comment: ""))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)

                HStack(spacing: 4) {
                    ForEach(SwimUnitSystem.allCases) { u in
                        let isSelected = unit == u
                        Button {
                            guard unitRaw != u.rawValue else { return }
                            PoolHaptics.selection()
                            withAnimation(PoolMotion.snappy) {
                                unitRaw = u.rawValue
                            }
                        } label: {
                            Text(u.localizedTitle)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                                .foregroundStyle(isSelected ? PoolPalette.abyssalBase : .white.opacity(0.72))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .padding(.horizontal, 8)
                                .background(
                                    isSelected ? Color.white : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
                        .accessibilityIdentifier("unitOption_\(u.rawValue)")
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            goalStepperRow(
                idKey: "weeklyGoal",
                title: NSLocalizedString("settings.weekly_goal", comment: ""),
                valueText: unit.formatDistance(weeklyGoalMeters),
                canDecrement: weeklyGoalMeters > 500,
                canIncrement: weeklyGoalMeters < 30_000,
                onDecrement: {
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) {
                        weeklyGoalMeters = max(500, weeklyGoalMeters - 250)
                    }
                },
                onIncrement: {
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) {
                        weeklyGoalMeters = min(30_000, weeklyGoalMeters + 250)
                    }
                }
            )

            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)

            goalStepperRow(
                idKey: "monthlyGoal",
                title: NSLocalizedString("settings.monthly_goal", comment: ""),
                valueText: unit.formatDistance(monthlyGoalMeters),
                canDecrement: monthlyGoalMeters > 1_000,
                canIncrement: monthlyGoalMeters < 100_000,
                onDecrement: {
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) {
                        monthlyGoalMeters = max(1_000, monthlyGoalMeters - 500)
                    }
                },
                onIncrement: {
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) {
                        monthlyGoalMeters = min(100_000, monthlyGoalMeters + 500)
                    }
                }
            )
        }
        .poolCard()
    }

    private func goalStepperRow(
        idKey: String,
        title: String,
        valueText: String,
        canDecrement: Bool,
        canIncrement: Bool,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
            Spacer()
            HStack(spacing: 10) {
                Button(action: onDecrement) {
                    Image(systemName: "minus")
                        .font(.caption.bold())
                        .foregroundStyle(canDecrement ? .white.opacity(0.85) : .white.opacity(0.22))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.07), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .disabled(!canDecrement)
                .accessibilityIdentifier("\(idKey)Decrement")

                Text(valueText)
                    .font(.subheadline.bold().monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(.white)
                    .frame(minWidth: 74)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("\(idKey)Value")

                Button(action: onIncrement) {
                    Image(systemName: "plus")
                        .font(.caption.bold())
                        .foregroundStyle(canIncrement ? .white.opacity(0.85) : .white.opacity(0.22))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.07), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .disabled(!canIncrement)
                .accessibilityIdentifier("\(idKey)Increment")
            }
        }
    }

    // MARK: - Export Card

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("settings.export_section", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.46))
                .textCase(.uppercase)

            if storeManager.isPro {
                if let csvURL {
                    ShareLink(item: csvURL) {
                        HStack {
                            Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.35))
                        }
                    }
                    .simultaneousGesture(TapGesture().onEnded {
                        LapTelemetry.track("csv_export_tapped")
                        LapObservability.log("export", level: .info, "Exported CSV file")
                    })
                }
            } else {
                Button(action: onShowPaywall) {
                    HStack {
                        Label(NSLocalizedString("settings.export_csv", comment: ""), systemImage: "lock.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.84))
                        Spacer()
                        Text("PRO")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.07), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                    }
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.98))
            }
        }
        .poolCard()
    }

    // MARK: - Beta Co-Creation Feedback Card

    private var betaCoCreationCard: some View {
        Button {
            PoolHaptics.impact(.light, intensity: 0.85)
            onShowFeedback()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PoolPalette.aquaGlow)
                    .frame(width: 34, height: 34)
                    .background(PoolPalette.aquaGlow.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(PoolPalette.aquaGlow.opacity(0.26), lineWidth: 0.5)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(NSLocalizedString("feedback.settings_title", comment: ""))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        if LapTelemetry.isBetaBuild {
                            Text("BETA")
                                .font(.system(size: 9, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(PoolPalette.aquaGlow)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(PoolPalette.aquaGlow.opacity(0.12), in: Capsule())
                        }
                    }
                    Text(NSLocalizedString("feedback.settings_subtitle", comment: ""))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.54))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .poolCard()
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.98))
        .accessibilityIdentifier("settingsFeedbackButton")
    }

    // MARK: - Legal Card

    private var legalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(NSLocalizedString("settings.legal", comment: ""))
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.46))
                .textCase(.uppercase)

            linkRow(title: NSLocalizedString("settings.privacy", comment: ""), url: AppConfig.privacyPolicyURL)
            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
            linkRow(title: NSLocalizedString("settings.terms", comment: ""), url: AppConfig.termsOfServiceURL)
            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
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
                    .foregroundStyle(.white.opacity(0.38))
            }
        }
    }
}
