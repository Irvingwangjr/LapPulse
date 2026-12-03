import SwiftUI

// MARK: - Subtle Animated TestFlight Co-Creation Pill (Noticeable, Aquatic, Non-Intrusive)

struct BetaWishPillButton: View {
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var auraBreathing = false
    @State private var shimmerPhase: CGFloat = -1.4

    var body: some View {
        Button {
            PoolHaptics.impact(.light, intensity: 0.85)
            action()
        } label: {
            HStack(spacing: 6) {
                ZStack {
                    if !reduceMotion {
                        Circle()
                            .fill(PoolPalette.aquaGlow.opacity(auraBreathing ? 0.34 : 0.12))
                            .frame(width: 22, height: 22)
                            .scaleEffect(auraBreathing ? 1.18 : 0.88)
                    }
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(PoolPalette.aquaGlow)
                        .rotationEffect(.degrees(auraBreathing && !reduceMotion ? 8 : -4))
                }
                .frame(width: 18, height: 18)

                Text(NSLocalizedString("feedback.pill_label", comment: ""))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                ZStack {
                    Capsule().fill(Color(poolHex: "#0B1018").opacity(0.90))
                    Capsule().fill(.ultraThinMaterial)
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                PoolPalette.aquaGlow.opacity(auraBreathing ? 0.45 : 0.24),
                                Color.white.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            )
            .overlay {
                if !reduceMotion {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    PoolPalette.aquaGlow.opacity(0.18),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .offset(x: shimmerPhase * 96)
                        .mask(Capsule())
                        .allowsHitTesting(false)
                }
            }
            .shadow(color: Color.black.opacity(0.45), radius: 10, x: 0, y: 5)
            .shadow(color: PoolPalette.aquaGlow.opacity(auraBreathing && !reduceMotion ? 0.18 : 0.06), radius: 12, x: 0, y: 2)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.93))
        .accessibilityLabel(NSLocalizedString("feedback.sheet_title", comment: ""))
        .accessibilityIdentifier("betaWishFloatingPill")
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 14)
        .scaleEffect(appeared ? 1 : 0.92)
        .onAppear {
            guard !appeared else { return }
            if reduceMotion {
                appeared = true
                return
            }
            withAnimation(PoolMotion.bouncy.delay(0.35)) {
                appeared = true
            }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                auraBreathing = true
            }
        }
        .task {
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(1.2))
            while !Task.isCancelled {
                shimmerPhase = -1.4
                withAnimation(.easeInOut(duration: 1.15)) {
                    shimmerPhase = 1.6
                }
                try? await Task.sleep(for: .seconds(5.2))
            }
        }
    }
}

// MARK: - 10-Second Beta Co-Creation Feedback Sheet

struct LapFeedbackSheet: View {
    let originScreen: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var categoryNamespace

    @State private var category: LapFeedbackCategory = .wish
    @State private var message: String = ""
    @State private var nickname: String = ""
    @State private var statusBanner: String?
    @State private var didSubmit = false
    @State private var rippleExpanded = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case message
        case nickname
    }

    private var trimmedLength: Int {
        message.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private var canSubmit: Bool {
        trimmedLength >= LapFeedbackValidator.minMessageLength
            && trimmedLength <= LapFeedbackValidator.maxMessageLength
    }

    var body: some View {
        ZStack {
            PoolBackdrop(accent: PoolPalette.aquaGlow, secondaryAccent: PoolPalette.poolBlue)

            if didSubmit {
                successStateView
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
            } else {
                formContentView
                    .transition(.opacity)
            }
        }
        .animation(PoolMotion.bouncy, value: didSubmit)
        .interactiveDismissDisabled(false)
    }

    // MARK: - Form View

    private var formContentView: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerSection
                categoryPicker
                messageInputSection
                nicknameSection

                if let statusBanner {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PoolPalette.goldPR)
                        Text(statusBanner)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.84))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PoolPalette.abyssalElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(PoolPalette.goldPR.opacity(0.30), lineWidth: 0.6)
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                submitButton

                Text(NSLocalizedString("feedback.privacy_note", comment: ""))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.42))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    PoolPulseDot(color: PoolPalette.mintLane, size: 6)
                    Text(NSLocalizedString("feedback.badge_live", comment: ""))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(PoolPalette.aquaGlow)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PoolPalette.aquaGlow.opacity(0.10), in: Capsule())
                .overlay(Capsule().strokeBorder(PoolPalette.aquaGlow.opacity(0.24), lineWidth: 0.5))

                Spacer()

                Button {
                    PoolHaptics.impact(.light, intensity: 0.6)
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.60))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                .accessibilityIdentifier("feedbackCloseButton")
            }

            Text(NSLocalizedString("feedback.sheet_title", comment: ""))
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(.white)

            Text(NSLocalizedString("feedback.sheet_subtitle", comment: ""))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var categoryPicker: some View {
        HStack(spacing: 6) {
            ForEach(LapFeedbackCategory.allCases) { item in
                let isSelected = category == item
                Button {
                    guard category != item else { return }
                    PoolHaptics.selection()
                    withAnimation(PoolMotion.snappy) {
                        category = item
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.sfSymbol)
                            .font(.system(size: 11, weight: .semibold))
                        Text(item.localizedTitle)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .foregroundStyle(isSelected ? PoolPalette.abyssalBase : .white.opacity(0.76))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 8)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white)
                                .matchedGeometryEffect(id: "feedbackCategoryHighlight", in: categoryNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("feedbackCategory_\(item.rawValue)")
            }
        }
        .padding(4)
        .background(PoolPalette.abyssalCard, in: Capsule())
        .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.6))
    }

    private var messageInputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(NSLocalizedString("feedback.message_label", comment: ""))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.62))
                Spacer()
                Text("\(min(message.count, LapFeedbackValidator.maxMessageLength))/\(LapFeedbackValidator.maxMessageLength)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(trimmedLength > LapFeedbackValidator.maxMessageLength ? PoolPalette.coralAlert : .white.opacity(0.38))
            }

            ZStack(alignment: .topLeading) {
                if message.isEmpty {
                    Text(placeholderForCategory(category))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.30))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $message)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .scrollContentBackground(.hidden)
                    .focused($focusedField, equals: .message)
                    .frame(minHeight: 118, maxHeight: 168)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .onChange(of: message) { _, newValue in
                        if newValue.count > LapFeedbackValidator.maxMessageLength {
                            message = String(newValue.prefix(LapFeedbackValidator.maxMessageLength))
                        }
                        if statusBanner != nil {
                            statusBanner = nil
                        }
                    }
                    .accessibilityIdentifier("feedbackMessageEditor")
            }
            .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        focusedField == .message ? PoolPalette.aquaGlow.opacity(0.55) : PoolPalette.hairline,
                        lineWidth: focusedField == .message ? 1.0 : 0.6
                    )
            )
            .animation(.easeOut(duration: 0.16), value: focusedField)
        }
    }

    private var nicknameSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(NSLocalizedString("feedback.nickname_label", comment: ""))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.62))

            TextField(
                "",
                text: $nickname,
                prompt: Text(NSLocalizedString("feedback.nickname_placeholder", comment: ""))
                    .foregroundColor(.white.opacity(0.30))
            )
            .font(.subheadline)
            .foregroundStyle(.white)
            .focused($focusedField, equals: .nickname)
            .submitLabel(.done)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(PoolPalette.abyssalCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        focusedField == .nickname ? PoolPalette.aquaGlow.opacity(0.55) : PoolPalette.hairline,
                        lineWidth: focusedField == .nickname ? 1.0 : 0.6
                    )
            )
            .onChange(of: nickname) { _, newValue in
                if newValue.count > LapFeedbackValidator.maxNicknameLength {
                    nickname = String(newValue.prefix(LapFeedbackValidator.maxNicknameLength))
                }
            }
            .accessibilityIdentifier("feedbackNicknameField")

            Text(NSLocalizedString("feedback.nickname_hint", comment: ""))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.44))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var submitButton: some View {
        Button {
            handleSubmit()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "paperplane.fill")
                    .font(.subheadline.weight(.semibold))
                Text(NSLocalizedString("feedback.submit_button", comment: ""))
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(canSubmit ? PoolPalette.abyssalBase : .white.opacity(0.40))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                canSubmit ? Color.white : Color.white.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.97))
        .disabled(!canSubmit)
        .accessibilityIdentifier("feedbackSubmitButton")
    }

    // MARK: - Celebratory Aquatic Ripple Success View

    private var successStateView: some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                if !reduceMotion {
                    Circle()
                        .stroke(PoolPalette.aquaGlow.opacity(rippleExpanded ? 0 : 0.45), lineWidth: 1.5)
                        .frame(width: 72, height: 72)
                        .scaleEffect(rippleExpanded ? 2.15 : 0.9)

                    Circle()
                        .stroke(PoolPalette.mintLane.opacity(rippleExpanded ? 0 : 0.35), lineWidth: 1.2)
                        .frame(width: 72, height: 72)
                        .scaleEffect(rippleExpanded ? 1.65 : 0.9)
                }

                Circle()
                    .fill(PoolPalette.mintLane.opacity(0.14))
                    .frame(width: 76, height: 76)
                    .overlay(
                        Circle()
                            .strokeBorder(PoolPalette.mintLane.opacity(0.45), lineWidth: 1)
                    )

                Image(systemName: "checkmark")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(PoolPalette.mintLane)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.15)) {
                    rippleExpanded = true
                }
            }

            VStack(spacing: 8) {
                Text(NSLocalizedString("feedback.sent_title", comment: ""))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)

                Text(NSLocalizedString("feedback.sent_subtitle", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
            }

            Button {
                PoolHaptics.impact(.light, intensity: 0.7)
                dismiss()
            } label: {
                Text(NSLocalizedString("feedback.done_button", comment: ""))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PoolPalette.abyssalBase)
                    .padding(.horizontal, 36)
                    .padding(.vertical, 13)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(BouncyButtonStyle(scale: 0.96))
            .padding(.top, 8)
            .accessibilityIdentifier("feedbackDoneButton")

            Spacer()
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Actions

    private func handleSubmit() {
        focusedField = nil
        let result = LapObservability.submitUserFeedback(
            category: category,
            message: message,
            nickname: nickname,
            originScreen: originScreen
        )
        switch result {
        case .sent:
            PoolHaptics.notify(.success)
            withAnimation(PoolMotion.bouncy) {
                didSubmit = true
            }
        case .cooldown(let remaining):
            PoolHaptics.notify(.warning)
            withAnimation(PoolMotion.snappy) {
                statusBanner = String(format: NSLocalizedString("feedback.cooldown_banner", comment: ""), remaining)
            }
        case .invalidMessage:
            PoolHaptics.notify(.warning)
            withAnimation(PoolMotion.snappy) {
                statusBanner = NSLocalizedString("feedback.too_short_banner", comment: "")
            }
        case .unavailable:
            PoolHaptics.notify(.warning)
            withAnimation(PoolMotion.snappy) {
                statusBanner = NSLocalizedString("feedback.unavailable_banner", comment: "")
            }
        }
    }

    private func placeholderForCategory(_ category: LapFeedbackCategory) -> String {
        switch category {
        case .wish:
            return NSLocalizedString("feedback.placeholder.wish", comment: "")
        case .bug:
            return NSLocalizedString("feedback.placeholder.bug", comment: "")
        case .ux:
            return NSLocalizedString("feedback.placeholder.ux", comment: "")
        }
    }
}
