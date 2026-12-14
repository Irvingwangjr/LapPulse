import SwiftUI
import UIKit

/// Kinetic Splash + Cal AI-Style Personalized Swimmer Profile Onboarding
/// Zero account required, 100% on-device, rich CoreHaptics typewriter & tactile distance ruler.
struct SwimOnboardingView: View {
    @Environment(SwimRepository.self) private var swimRepo
    @Environment(SwimmerProfileStore.self) private var profile
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Binding var unitRaw: String
    @Binding var monthlyGoalMeters: Double
    @Binding var weeklyGoalMeters: Double
    let onComplete: () -> Void

    // Steps: 0 = Kinetic Splash, 1 = Device, 2 = Goal, 3 = Stroke & Pool, 4 = Level & Tactile Ruler, 5 = Cal AI Generating -> Plan Ready
    @State private var step = 0
    @State private var movingForward = true

    // Kinetic Splash Typewriter state
    @State private var phraseIndex = 0
    @State private var typedText = ""
    @State private var cursorVisible = true
    @State private var orbBreath = false

    // Step 4 Drafts
    @State private var draftMonthlyMeters: Double = 12_000

    // Step 5 Cal AI Plan Generation animation state
    @State private var buildProgress: Double = 0
    @State private var completedChecks: Int = 0
    @State private var planReady = false
    @State private var isConnectingHealth = false
    @State private var showingSwolfHelp = false

    private let totalQuizSteps = 5

    private let kineticPhrases: [(accentHex: String, textKey: String)] = [
        ("#5AC8FA", "onboarding.kinetic_1"),
        ("#0A84FF", "onboarding.kinetic_2"),
        ("#30D158", "onboarding.kinetic_3"),
        ("#E5C07B", "onboarding.kinetic_4")
    ]

    private var unit: SwimUnitSystem {
        SwimUnitSystem(rawValue: unitRaw) ?? .systemDefault
    }

    private var currentAccent: Color {
        switch step {
        case 0: return Color(poolHex: kineticPhrases[phraseIndex].accentHex)
        case 1: return Color(poolHex: "#38BDF8")
        case 2: return Color(poolHex: "#22D3EE")
        case 3: return Color(poolHex: "#0EA5E9")
        case 4: return Color(poolHex: "#34D399")
        default: return Color(poolHex: "#0EA5E9")
        }
    }

    private var currentFullPhrase: String {
        NSLocalizedString(kineticPhrases[phraseIndex].textKey, comment: "")
    }

    private var kineticCursorLine: Text {
        let content = Text(typedText)
            .font(.system(size: 32, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
        let spacer = Text(typedText.isEmpty ? "" : " ")
            .font(.system(size: 32, weight: .bold, design: .rounded))
        let dot = Text(Image(systemName: "circle.fill"))
            .font(.system(size: 18, weight: .bold))
            .baselineOffset(3)
            .foregroundStyle(cursorVisible ? currentAccent : currentAccent.opacity(0.08))
        return content + spacer + dot
    }

    var body: some View {
        ZStack {
            // Zero-blur GPU RadialGradient OLED gallery backdrop (120FPS locked)
            Color(poolHex: "#000000")
                .ignoresSafeArea()

            RadialGradient(
                colors: [currentAccent.opacity(0.11), Color.clear],
                center: UnitPoint(x: 0.5, y: step == 0 ? 0.22 : 0.06),
                startRadius: 10,
                endRadius: 310
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.65), value: step)
            .animation(.easeInOut(duration: 0.80), value: phraseIndex)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topNavigationBar

                Group {
                    switch step {
                    case 0: kineticSplashStep
                    case 1: deviceSelectionStep
                    case 2: goalSelectionStep
                    case 3: strokeAndPoolStep
                    case 4: levelAndRulerStep
                    default: calAIPlanStep
                    }
                }
                .id(step)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: movingForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: movingForward ? .leading : .trailing).combined(with: .opacity)
                    )
                )
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 560 : .infinity)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            let recommended = profile.skillLevel.recommendedMonthlyMeters(for: unit)
            let isDefaultMetric12k = abs(monthlyGoalMeters - 12_000) < 1.0 && unit == .imperial
            let initialMeters = (monthlyGoalMeters > 0 && !isDefaultMetric12k) ? monthlyGoalMeters : recommended
            draftMonthlyMeters = max(2_000, min(40_000, initialMeters))
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let idx = args.firstIndex(of: "-qaOnbStep"), idx + 1 < args.count, let s = Int(args[idx + 1]) {
                step = s
                if s == 5 {
                    buildProgress = 1.0
                    completedChecks = 3
                    planReady = true
                }
            }
            #endif
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                orbBreath = true
            }
        }
        .task {
            await runKineticLoop()
        }
        .sheet(isPresented: $showingSwolfHelp) {
            SwolfExplainerSheet(
                highlightSwolf: Double(profile.targetSwolfRange.lowerBound + profile.targetSwolfRange.upperBound) / 2.0,
                poolLengthMeters: profile.poolLengthMeters
            )
        }
    }

    // MARK: - Top Bar (Back + Cal AI Continuous Progress Bar + Skip)

    private var topNavigationBar: some View {
        HStack(spacing: 14) {
            if step > 0 && !(step == 5 && !planReady) {
                Button {
                    goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.10), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
            } else {
                Color.clear.frame(width: 36, height: 36)
            }

            if step > 0 {
                GeometryReader { geo in
                    let pct = min(1.0, CGFloat(step) / CGFloat(totalQuizSteps))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.14))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(18, geo.size.width * pct))
                            .animation(PoolMotion.bouncy, value: step)
                    }
                }
                .frame(height: 6)
            } else {
                Spacer()
            }

            if step < 5 {
                Button(NSLocalizedString("onboarding.skip", comment: "")) {
                    PoolHaptics.impact(.light)
                    persistAndFinish(connectHealth: false, enableDemo: false, enableDemoIfEmpty: true)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.68))
                .buttonStyle(BouncyButtonStyle())
                .accessibilityIdentifier("onboardingSkipButton")
            } else {
                Color.clear.frame(width: 36, height: 36)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: - Step 0: Kinetic Typewriter Splash (CoreHaptics)

    private var kineticSplashStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            Spacer()

            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(PoolPalette.abyssalCard)
                            .frame(width: 56, height: 56)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(currentAccent.opacity(orbBreath ? 0.55 : 0.26), lineWidth: 1)
                            )

                        Image(systemName: "figure.pool.swim")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .symbolEffect(.pulse, value: phraseIndex)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("LAPPULSE")
                            .font(.caption.weight(.heavy))
                            .tracking(2.6)
                            .foregroundStyle(.white)
                        Text(NSLocalizedString("onboarding.tagline", comment: ""))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(currentAccent.opacity(0.92))
                    }
                }

                kineticCursorLine
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    .animation(nil, value: typedText)
                    .animation(.easeInOut(duration: 0.14), value: cursorVisible)

                Text(NSLocalizedString("onboarding.welcome_sub", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.76))
                    .lineSpacing(4)

                // Swimmer-First Performance Highlight Pills (Apple Keynote Style)
                HStack(spacing: 8) {
                    splashChip(icon: "bolt.fill", text: NSLocalizedString("onboarding.chip_pace", comment: ""))
                    splashChip(icon: "water.waves", text: NSLocalizedString("onboarding.chip_strokes", comment: ""))
                    splashChip(icon: "trophy.fill", text: NSLocalizedString("onboarding.chip_prs", comment: ""))
                }
            }
            .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 14) {
                Button {
                    PoolHaptics.impact(.medium)
                    advance(to: 1)
                } label: {
                    HStack(spacing: 8) {
                        Text(NSLocalizedString("onboarding.start_cta", comment: ""))
                            .font(.headline.weight(.bold))
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(PoolPalette.abyssalBase)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.97))
                .accessibilityIdentifier("onboardingStartButton")

                Text(NSLocalizedString("onboarding.duration_hint", comment: ""))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.42))
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 26)
        }
    }

    private func splashChip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.68))
            Text(text)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.80))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(PoolPalette.abyssalCard, in: Capsule())
        .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
    }

    // MARK: - Step 1: Watch / Device Selector

    private var deviceSelectionStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            stepHeader(
                title: NSLocalizedString("onboarding.step_device_title", comment: ""),
                subtitle: NSLocalizedString("onboarding.step_device_sub", comment: "")
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(SwimDeviceSource.allCases) { item in
                        let selected = profile.device == item
                        quizOptionCard(
                            icon: item.icon,
                            accent: Color(poolHex: item.accentHex),
                            title: item.localizedTitle,
                            subtitle: item.localizedSubtitle,
                            isSelected: selected
                        ) {
                            PoolHaptics.impact(.medium, intensity: 0.85)
                            withAnimation(PoolMotion.bouncy) {
                                profile.device = item
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 4)
            }

            primaryContinueButton(title: NSLocalizedString("onboarding.continue_cta", comment: "")) {
                advance(to: 2)
            }
        }
    }

    // MARK: - Step 2: Primary Swim Goal

    private var goalSelectionStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            stepHeader(
                title: NSLocalizedString("onboarding.step_goal_title", comment: ""),
                subtitle: NSLocalizedString("onboarding.step_goal_sub", comment: "")
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(SwimPrimaryGoal.allCases) { item in
                        let selected = profile.goal == item
                        quizOptionCard(
                            icon: item.icon,
                            accent: Color(poolHex: item.accentHex),
                            title: item.localizedTitle,
                            subtitle: item.localizedSubtitle,
                            isSelected: selected
                        ) {
                            PoolHaptics.impact(.medium, intensity: 0.85)
                            withAnimation(PoolMotion.bouncy) {
                                profile.goal = item
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 4)
            }

            primaryContinueButton(title: NSLocalizedString("onboarding.continue_cta", comment: "")) {
                advance(to: 3)
            }
        }
    }

    // MARK: - Step 3: Favorite Stroke + Home Pool Length

    private var strokeAndPoolStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            stepHeader(
                title: NSLocalizedString("onboarding.step_pool_title", comment: ""),
                subtitle: NSLocalizedString("onboarding.step_pool_sub", comment: "")
            )

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    // Home Pool Length (auto-syncs meters vs yards)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(NSLocalizedString("onboarding.home_pool_label", comment: ""))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.68))
                            .textCase(.uppercase)

                        HStack(spacing: 10) {
                            poolLengthTile(label: "25 m", sub: NSLocalizedString("onboarding.pool_short", comment: ""), meters: 25.0, unitSystem: .metric)
                            poolLengthTile(label: "50 m", sub: NSLocalizedString("onboarding.pool_olympic", comment: ""), meters: 50.0, unitSystem: .metric)
                            poolLengthTile(label: "25 yd", sub: NSLocalizedString("onboarding.pool_yards", comment: ""), meters: 22.86, unitSystem: .imperial)
                        }
                    }

                    // Primary Stroke Picker
                    VStack(alignment: .leading, spacing: 10) {
                        Text(NSLocalizedString("onboarding.favorite_stroke_label", comment: ""))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.68))
                            .textCase(.uppercase)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(SwimStrokeStyle.allCases) { stroke in
                                let selected = profile.favoriteStroke == stroke
                                Button {
                                    PoolHaptics.impact(.light, intensity: 0.9)
                                    withAnimation(PoolMotion.bouncy) {
                                        profile.favoriteStroke = stroke
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        ZStack {
                                            Circle()
                                                .fill(stroke.tintColor.opacity(selected ? 0.35 : 0.16))
                                                .frame(width: 36, height: 36)
                                            Image(systemName: stroke.sfSymbol)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(stroke.tintColor)
                                        }
                                        Text(stroke.localizedTitle)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(selected ? PoolPalette.abyssalElevated : PoolPalette.abyssalCard)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(selected ? Color.white : PoolPalette.hairline, lineWidth: selected ? 1.4 : 0.5)
                                    )
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.95))
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
            }

            primaryContinueButton(title: NSLocalizedString("onboarding.continue_cta", comment: "")) {
                advance(to: 4)
            }
        }
    }

    private func poolLengthTile(label: String, sub: String, meters: Double, unitSystem: SwimUnitSystem) -> some View {
        let selected = abs(profile.poolLengthMeters - meters) < 0.5
        return Button {
            PoolHaptics.impact(.medium, intensity: 0.8)
            withAnimation(PoolMotion.bouncy) {
                profile.poolLengthMeters = meters
                unitRaw = unitSystem.rawValue
                draftMonthlyMeters = profile.skillLevel.recommendedMonthlyMeters(for: unitSystem)
            }
        } label: {
            VStack(spacing: 5) {
                Text(label)
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(.white)
                Text(sub)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.66))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? PoolPalette.abyssalElevated : PoolPalette.abyssalCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Color.white : PoolPalette.hairline, lineWidth: selected ? 1.4 : 0.5)
            )
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.95))
    }

    // MARK: - Step 4: Skill Level + Cal AI Signature Tactile Distance Ruler

    private var levelAndRulerStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: NSLocalizedString("onboarding.step_level_title", comment: ""),
                subtitle: NSLocalizedString("onboarding.step_level_sub", comment: "")
            )

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // 2x2 Skill Level Grid
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(SwimSkillLevel.allCases) { level in
                            let selected = profile.skillLevel == level
                            Button {
                                PoolHaptics.impact(.medium, intensity: 0.85)
                                withAnimation(PoolMotion.bouncy) {
                                    profile.skillLevel = level
                                    draftMonthlyMeters = level.recommendedMonthlyMeters(for: unit)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: level.icon)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(selected ? PoolPalette.aquaGlow : .white.opacity(0.65))
                                        Spacer()
                                        if selected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption)
                                                .foregroundStyle(PoolPalette.aquaGlow)
                                        }
                                    }
                                    Text(level.localizedTitle)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.white)
                                    Text(level.localizedPaceHint)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.65))
                                        .lineLimit(1)
                                }
                                .padding(13)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(selected ? PoolPalette.abyssalElevated : PoolPalette.abyssalCard)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(selected ? Color.white : PoolPalette.hairline, lineWidth: selected ? 1.4 : 0.5)
                                )
                            }
                            .buttonStyle(BouncyButtonStyle(scale: 0.95))
                        }
                    }

                    // Weekly Frequency Picker
                    VStack(alignment: .leading, spacing: 8) {
                        Text(NSLocalizedString("onboarding.weekly_sessions_label", comment: ""))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.68))
                            .textCase(.uppercase)

                        HStack(spacing: 10) {
                            ForEach([2, 3, 4, 5], id: \.self) { count in
                                let selected = profile.weeklySessions == count
                                Button {
                                    PoolHaptics.selection()
                                    withAnimation(PoolMotion.snappy) {
                                        profile.weeklySessions = count
                                    }
                                } label: {
                                    Text(String(format: NSLocalizedString("onboarding.sessions_per_week", comment: ""), count))
                                        .font(.caption.bold())
                                        .foregroundStyle(selected ? Color(poolHex: "#040C18") : .white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(selected ? Color.white : Color.white.opacity(0.08))
                                        )
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.94))
                            }
                        }
                    }

                    // Cal AI-Style Tactile Ratchet Distance Ruler
                    VStack(spacing: 8) {
                        HStack {
                            Text(NSLocalizedString("onboarding.monthly_ruler_label", comment: ""))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white.opacity(0.68))
                                .textCase(.uppercase)
                            Spacer()
                            Text(NSLocalizedString("onboarding.drag_ruler_hint", comment: ""))
                                .font(.caption2)
                                .foregroundStyle(PoolPalette.aquaGlow.opacity(0.85))
                        }

                        HapticDistanceRuler(
                            valueMeters: $draftMonthlyMeters,
                            unit: unit
                        )
                    }
                }
                .padding(.horizontal, 22)
            }

            primaryContinueButton(title: NSLocalizedString("onboarding.generate_plan_cta", comment: "")) {
                monthlyGoalMeters = draftMonthlyMeters
                weeklyGoalMeters = max(1_000, (draftMonthlyMeters / 4.0 / 250.0).rounded() * 250.0)
                advance(to: 5)
                Task { await runPlanCalibrationAnimation() }
            }
        }
    }

    // MARK: - Step 5: Cal AI Dynamic Plan Builder -> Swimmer Blueprint -> HealthKit Connect

    private var calAIPlanStep: some View {
        VStack(spacing: 20) {
            if !planReady {
                Spacer()

                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 12)
                        .frame(width: 146, height: 146)

                    Circle()
                        .trim(from: 0, to: buildProgress)
                        .stroke(
                            LinearGradient(
                                colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow, PoolPalette.mintLane],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 146, height: 146)
                        .shadow(color: PoolPalette.aquaGlow.opacity(0.45), radius: 14)

                    VStack(spacing: 2) {
                        Text("\(Int((buildProgress * 100).rounded()))%")
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(.white)
                        Text("SWOLF · PACE")
                            .font(.caption2.bold())
                            .tracking(1.4)
                            .foregroundStyle(PoolPalette.aquaGlow)
                    }
                }

                Text(NSLocalizedString("onboarding.building_title", comment: ""))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    calibrationRow(
                        done: completedChecks >= 1,
                        text: String(format: NSLocalizedString("onboarding.check_pool", comment: ""), unit.formatShortPoolLength(profile.poolLengthMeters))
                    )
                    calibrationRow(
                        done: completedChecks >= 2,
                        text: String(format: NSLocalizedString("onboarding.check_swolf", comment: ""), profile.targetSwolfLabel)
                    )
                    calibrationRow(
                        done: completedChecks >= 3,
                        text: String(format: NSLocalizedString("onboarding.check_goal", comment: ""), unit.formatDistance(monthlyGoalMeters))
                    )
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 24)

                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(PoolPalette.mintLane)
                                Text(NSLocalizedString("onboarding.plan_ready_badge", comment: ""))
                                    .font(.caption.bold())
                                    .foregroundStyle(PoolPalette.mintLane)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(PoolPalette.mintLane.opacity(0.16), in: Capsule())

                            Text(NSLocalizedString("onboarding.plan_ready_title", comment: ""))
                                .font(.system(size: 27, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 4)

                        // Personalized Blueprint Card (Swiss 2×2 Cross-Hairline Grid — ZERO Nested Colored Boxes!)
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(profile.favoriteStroke.tintColor)
                                        .frame(width: 6.5, height: 6.5)
                                    Text(profile.favoriteStroke.localizedTitle)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                }
                                Spacer()
                                Text(unit.formatShortPoolLength(profile.poolLengthMeters))
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.54))
                            }

                            Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                            VStack(spacing: 0) {
                                HStack(spacing: 0) {
                                    blueprintMetric(
                                        label: NSLocalizedString("hub.monthly_distance", comment: ""),
                                        value: unit.formatDistance(monthlyGoalMeters),
                                        accent: .white
                                    )
                                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5)
                                    blueprintMetric(
                                        label: NSLocalizedString("onboarding.target_pace", comment: ""),
                                        value: "\(SwimFormatters.formatPace(profile.targetPaceSeconds(unit: unit)))\(unit.paceUnitLabel)",
                                        accent: PoolPalette.aquaGlow
                                    )
                                }

                                Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                                HStack(spacing: 0) {
                                    Button {
                                        PoolHaptics.impact(.light)
                                        showingSwolfHelp = true
                                    } label: {
                                        blueprintMetric(
                                            label: "\(NSLocalizedString("onboarding.target_swolf", comment: "")) ⓘ",
                                            value: "\(profile.targetSwolfLabel) ↓",
                                            accent: PoolPalette.mintLane
                                        )
                                    }
                                    .buttonStyle(.plain)

                                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5)

                                    blueprintMetric(
                                        label: NSLocalizedString("onboarding.est_burn", comment: ""),
                                        value: "~\(profile.skillLevel.estimatedCaloriesPerSession) kcal",
                                        accent: PoolPalette.goldPR
                                    )
                                }
                            }

                            Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: profile.goal.icon)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color(poolHex: profile.goal.accentHex))
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(profile.goal.localizedTitle)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(profile.layoutConfig.localizedCustomizationSummary)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.60))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .poolCard()

                        // Quiet HealthKit Reassurance Note
                        HStack(spacing: 10) {
                            Image(systemName: "heart.text.square.fill")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.76))
                            Text(NSLocalizedString("onboarding.health_privacy_note", comment: ""))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.64))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .poolCard(cornerRadius: 14, padding: 14)
                    }
                    .padding(.horizontal, 22)
                }

                VStack(spacing: 10) {
                    if profile.layoutConfig.prefersManualEntry {
                        Button {
                            PoolHaptics.impact(.medium)
                            persistAndFinish(connectHealth: false, enableDemo: false)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.circle.fill")
                                Text(NSLocalizedString("onboarding.start_manual", comment: ""))
                                    .font(.headline.weight(.bold))
                            }
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
                    } else {
                        Button {
                            PoolHaptics.impact(.medium)
                            isConnectingHealth = true
                            Task {
                                await swimRepo.requestHealthKitAndSync()
                                isConnectingHealth = false
                                persistAndFinish(connectHealth: true, enableDemoIfEmpty: true)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isConnectingHealth {
                                    ProgressView().tint(Color(poolHex: "#040C18"))
                                } else {
                                    Image(systemName: "heart.text.square.fill")
                                    Text(NSLocalizedString("hub.connect_health", comment: ""))
                                        .font(.headline.weight(.bold))
                                }
                            }
                            .foregroundStyle(PoolPalette.abyssalBase)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(BouncyButtonStyle(scale: 0.97))
                        .disabled(isConnectingHealth)
                    }

                    Button {
                        PoolHaptics.impact(.light)
                        persistAndFinish(connectHealth: false, enableDemo: true)
                    } label: {
                        Text(NSLocalizedString("hub.try_demo", comment: ""))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                            )
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.97))
                    .accessibilityIdentifier("onboardingTryDemoButton")
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
            }
        }
    }

    private func calibrationRow(done: Bool, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle.dashed")
                .font(.body.bold())
                .foregroundStyle(done ? PoolPalette.mintLane : .white.opacity(0.35))
                .scaleEffect(done ? 1.08 : 1.0)
                .animation(PoolMotion.bouncy, value: done)
            Text(text)
                .font(.subheadline.weight(done ? .semibold : .regular))
                .foregroundStyle(done ? .white : .white.opacity(0.55))
        }
    }

    private func blueprintMetric(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
    }

    // MARK: - Shared Step Components

    private func stepHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.68))
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
    }

    private func quizOptionCard(
        icon: String,
        accent: Color,
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(accent.opacity(isSelected ? 0.30 : 0.14))
                        .frame(width: 48, height: 48)
                    Image(systemName: icon)
                        .font(.title3.bold())
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.66))
                        .lineLimit(2)
                }

                Spacer(minLength: 6)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.white : .white.opacity(0.24))
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? PoolPalette.abyssalElevated : PoolPalette.abyssalCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.white : PoolPalette.hairline, lineWidth: isSelected ? 1.4 : 0.5)
            )
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.98))
    }

    private func primaryContinueButton(title: String, action: @escaping () -> Void) -> some View {
        Button {
            PoolHaptics.impact(.medium, intensity: 0.9)
            action()
        } label: {
            HStack(spacing: 8) {
                Text(title)
                    .font(.headline.weight(.bold))
                Image(systemName: "arrow.right")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(PoolPalette.abyssalBase)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.97))
        .accessibilityIdentifier("onboardingContinueButton")
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .padding(.top, 4)
    }

    // MARK: - Navigation & Animations

    private func advance(to nextStep: Int) {
        movingForward = true
        withAnimation(PoolMotion.bouncy) {
            step = nextStep
        }
    }

    private func goBack() {
        PoolHaptics.impact(.light, intensity: 0.7)
        movingForward = false
        withAnimation(PoolMotion.bouncy) {
            step = max(0, step - 1)
            if step < 5 {
                planReady = false
                buildProgress = 0
                completedChecks = 0
            }
        }
    }

    private func persistAndFinish(connectHealth: Bool, enableDemo: Bool = false, enableDemoIfEmpty: Bool = false) {
        monthlyGoalMeters = draftMonthlyMeters
        weeklyGoalMeters = max(1_000, (draftMonthlyMeters / 4.0 / 250.0).rounded() * 250.0)
        if enableDemo {
            swimRepo.useDemoData = true
        } else if enableDemoIfEmpty && swimRepo.healthKitSessions.isEmpty {
            swimRepo.useDemoData = true
        }
        PoolHaptics.notify(.success)
        onComplete()
    }

    @MainActor
    private func runPlanCalibrationAnimation() async {
        let haptics = KineticHapticEngine()
        defer { haptics.stop() }

        planReady = false
        buildProgress = 0
        completedChecks = 0

        for tick in 1...25 {
            guard !Task.isCancelled, step == 5 else { return }
            withAnimation(.linear(duration: 0.07)) {
                buildProgress = Double(tick) / 25.0
            }
            if tick == 8 {
                completedChecks = 1
                haptics.tick(intensity: 0.75, sharpness: 0.75)
            } else if tick == 16 {
                completedChecks = 2
                haptics.tick(intensity: 0.85, sharpness: 0.80)
            } else if tick == 24 {
                completedChecks = 3
                haptics.tick(intensity: 1.0, sharpness: 0.50)
            } else if tick.isMultiple(of: 3) {
                haptics.tick(intensity: 0.35, sharpness: 0.85)
            }
            try? await Task.sleep(nanoseconds: 72_000_000)
        }
        try? await Task.sleep(nanoseconds: 240_000_000)
        guard !Task.isCancelled, step == 5 else { return }
        PoolHaptics.notify(.success)
        withAnimation(PoolMotion.bouncy) {
            planReady = true
        }
    }

    @MainActor
    private func runKineticLoop() async {
        let haptics = KineticHapticEngine()
        defer { haptics.stop() }

        while !Task.isCancelled {
            guard step == 0 else {
                try? await Task.sleep(nanoseconds: 300_000_000)
                continue
            }

            typedText = ""
            cursorVisible = true

            for _ in 0..<2 {
                guard !Task.isCancelled, step == 0 else { break }
                cursorVisible = true
                haptics.tick(intensity: 0.45, sharpness: 0.30)
                try? await Task.sleep(nanoseconds: 240_000_000)
                guard !Task.isCancelled, step == 0 else { break }
                cursorVisible = false
                try? await Task.sleep(nanoseconds: 240_000_000)
            }
            guard !Task.isCancelled else { return }
            guard step == 0 else { continue }

            cursorVisible = true
            let characters = Array(currentFullPhrase)
            let isCJK = characters.contains { $0.unicodeScalars.first.map { $0.value >= 0x4E00 && $0.value <= 0x9FFF } ?? false }
            let typeDelayNs: UInt64 = isCJK ? 65_000_000 : 38_000_000
            let eraseDelayNs: UInt64 = isCJK ? 38_000_000 : 22_000_000
            let stride = isCJK ? 1 : 2

            for (idx, char) in characters.enumerated() {
                guard !Task.isCancelled else { return }
                if step != 0 { break }
                typedText.append(char)
                if idx.isMultiple(of: stride) && char != " " {
                    haptics.tick(intensity: 0.90, sharpness: 0.85)
                }
                try? await Task.sleep(nanoseconds: typeDelayNs)
            }
            guard !Task.isCancelled else { return }
            guard step == 0 else { continue }

            haptics.tick(intensity: 0.95, sharpness: 0.40)

            try? await Task.sleep(nanoseconds: 520_000_000)
            guard !Task.isCancelled, step == 0 else { continue }
            cursorVisible = false
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled, step == 0 else { continue }
            cursorVisible = true
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled, step == 0 else { continue }

            var removed = 0
            while !typedText.isEmpty {
                guard !Task.isCancelled else { return }
                if step != 0 { break }
                typedText.removeLast()
                removed += 1
                if removed.isMultiple(of: stride) {
                    haptics.tick(intensity: 0.65, sharpness: 0.90)
                }
                try? await Task.sleep(nanoseconds: eraseDelayNs)
            }
            guard !Task.isCancelled else { return }
            guard step == 0 else { continue }

            withAnimation(.easeInOut(duration: 0.55)) {
                phraseIndex = (phraseIndex + 1) % kineticPhrases.count
            }
            try? await Task.sleep(nanoseconds: 140_000_000)
        }
    }
}

// MARK: - Cal AI Signature Haptic Ratchet Distance Ruler

private struct HapticDistanceRuler: View {
    @Binding var valueMeters: Double
    let unit: SwimUnitSystem

    @State private var dragStartMeters: Double?
    @State private var haptics = KineticHapticEngine()

    private let minMeters: Double = 2_000
    private let maxMeters: Double = 40_000
    private let stepMeters: Double = 500
    private let tickSpacing: CGFloat = 12

    private var currentStepIndex: Int {
        Int(((valueMeters - minMeters) / stepMeters).rounded())
    }

    private var totalSteps: Int {
        Int((maxMeters - minMeters) / stepMeters)
    }

    var body: some View {
        let stripWidth = CGFloat(totalSteps) * tickSpacing + 2
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                Button {
                    let next = max(minMeters, valueMeters - stepMeters)
                    if next != valueMeters {
                        valueMeters = next
                        haptics.tick(intensity: 0.7, sharpness: 0.85)
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.10), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))

                Text(unit.formatDistance(valueMeters))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(.white)
                    .frame(minWidth: 148)
                    .animation(.snappy(duration: 0.15), value: valueMeters)

                Button {
                    let next = min(maxMeters, valueMeters + stepMeters)
                    if next != valueMeters {
                        valueMeters = next
                        haptics.tick(intensity: 0.7, sharpness: 0.85)
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.10), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
            }

            GeometryReader { geo in
                let centerX = geo.size.width / 2
                let selectedLocalX = CGFloat(currentStepIndex) * tickSpacing + 1
                let stripCenterX = centerX + stripWidth / 2 - selectedLocalX

                ZStack {
                    HStack(alignment: .bottom, spacing: tickSpacing - 2) {
                        ForEach(0...totalSteps, id: \.self) { idx in
                            let isMajor = idx.isMultiple(of: 4)
                            let isMid = idx.isMultiple(of: 2)
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(
                                    idx == currentStepIndex
                                        ? PoolPalette.aquaGlow
                                        : (isMajor ? Color.white.opacity(0.62) : Color.white.opacity(0.24))
                                )
                                .frame(width: 2, height: isMajor ? 34 : (isMid ? 22 : 14))
                        }
                    }
                    .frame(width: stripWidth, alignment: .leading)
                    .position(x: stripCenterX, y: 27)

                    // Center glowing needle
                    Capsule()
                        .fill(PoolPalette.aquaGlow)
                        .frame(width: 3.5, height: 46)
                        .shadow(color: PoolPalette.aquaGlow.opacity(0.85), radius: 8)
                }
                .clipped()
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            if dragStartMeters == nil {
                                dragStartMeters = valueMeters
                                haptics.prepare()
                            }
                            let start = dragStartMeters ?? valueMeters
                            let deltaSteps = (-value.translation.width / tickSpacing).rounded()
                            let proposed = min(maxMeters, max(minMeters, start + deltaSteps * stepMeters))
                            if proposed != valueMeters {
                                valueMeters = proposed
                                let isMajor = Int(proposed).isMultiple(of: 2_000)
                                haptics.tick(intensity: isMajor ? 0.92 : 0.62, sharpness: isMajor ? 0.72 : 0.92)
                            }
                        }
                        .onEnded { _ in
                            dragStartMeters = nil
                        }
                )
            }
            .frame(height: 54)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 14)
        .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
        )
        .onDisappear {
            haptics.stop()
        }
    }
}
