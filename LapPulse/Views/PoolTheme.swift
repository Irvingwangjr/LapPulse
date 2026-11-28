import CoreHaptics
import SwiftUI
import UIKit

// MARK: - App Tabs (Full-Screen Horizontal Swipe + Floating Glass Pill)

enum PoolTab: Int, CaseIterable, Identifiable {
    case hub = 0
    case log = 1
    case records = 2
    case settings = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .hub: return NSLocalizedString("tab.hub", comment: "")
        case .log: return NSLocalizedString("tab.log", comment: "")
        case .records: return NSLocalizedString("tab.records", comment: "")
        case .settings: return NSLocalizedString("tab.settings", comment: "")
        }
    }

    var icon: String {
        switch self {
        case .hub: return "figure.pool.swim"
        case .log: return "list.bullet.rectangle.portrait.fill"
        case .records: return "trophy.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .hub: return PoolPalette.poolBlue
        case .log: return Color(poolHex: "#2563EB")
        case .records: return PoolPalette.goldPR
        case .settings: return Color(poolHex: "#6366F1")
        }
    }

    var secondaryAccentColor: Color {
        switch self {
        case .hub: return PoolPalette.aquaGlow
        case .log: return Color(poolHex: "#22D3EE")
        case .records: return PoolPalette.mintLane
        case .settings: return PoolPalette.aquaGlow
        }
    }
}

// MARK: - Abyssal Aquatic Palette

enum PoolPalette {
    static let abyssalBase = Color(poolHex: "#040C18")
    static let abyssalCard = Color(poolHex: "#0B192E")
    static let abyssalElevated = Color(poolHex: "#102340")
    static let deepOcean = Color(poolHex: "#031D38")
    static let poolBlue = Color(poolHex: "#0EA5E9")
    static let aquaGlow = Color(poolHex: "#22D3EE")
    static let mintLane = Color(poolHex: "#10B981")
    static let goldPR = Color(poolHex: "#F59E0B")
    static let coralAlert = Color(poolHex: "#F43F5E")
}

// MARK: - Centralized Spring Motion Tokens

enum PoolMotion {
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.76)
    static let bouncy = Animation.spring(response: 0.44, dampingFraction: 0.66)
    static let gentle = Animation.spring(response: 0.58, dampingFraction: 0.84)
}

// MARK: - CoreHaptics Kinetic & Ratchet Engine + Quick Haptic Triggers

@MainActor
final class KineticHapticEngine {
    private var engine: CHHapticEngine?
    private let rigidFallback = UIImpactFeedbackGenerator(style: .rigid)
    private let mediumFallback = UIImpactFeedbackGenerator(style: .medium)

    init() {
        prepare()
    }

    func prepare() {
        rigidFallback.prepare()
        mediumFallback.prepare()
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let eng = try CHHapticEngine()
            eng.playsHapticsOnly = true
            eng.isAutoShutdownEnabled = false
            eng.resetHandler = { [weak eng] in
                try? eng?.start()
            }
            try eng.start()
            self.engine = eng
        } catch {
            self.engine = nil
        }
    }

    func tick(intensity: Float, sharpness: Float) {
        if let engine {
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                ],
                relativeTime: 0
            )
            do {
                let pattern = try CHHapticPattern(events: [event], parameters: [])
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {
                try? engine.start()
            }
        }
        if sharpness > 0.6 {
            rigidFallback.impactOccurred(intensity: CGFloat(intensity))
            rigidFallback.prepare()
        } else {
            mediumFallback.impactOccurred(intensity: CGFloat(intensity))
            mediumFallback.prepare()
        }
    }

    func stop() {
        engine?.stop(completionHandler: nil)
    }
}

@MainActor
enum PoolHaptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium, intensity: CGFloat = 1.0) {
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.prepare()
        gen.impactOccurred(intensity: intensity)
    }

    static func selection() {
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(type)
    }
}

// MARK: - Tactile Bouncy Button Style

struct BouncyButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(PoolMotion.bouncy, value: configuration.isPressed)
    }
}

// MARK: - Breathing Pulse Indicator Dot

struct PoolPulseDot: View {
    let color: Color
    var size: CGFloat = 7
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.45))
                .frame(width: size, height: size)
                .scaleEffect(pulsing ? 2.2 : 1.0)
                .opacity(pulsing ? 0.0 : 0.75)
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                pulsing = true
            }
        }
    }
}

// MARK: - Dynamic Abyssal Aquatic Aurora Backdrop

struct PoolBackdrop: View {
    var accent: Color = PoolPalette.poolBlue
    var secondaryAccent: Color = PoolPalette.aquaGlow

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(poolHex: "#030A14"),
                    Color(poolHex: "#061529"),
                    Color(poolHex: "#040E1D")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.24))
                        .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                        .blur(radius: 85)
                        .offset(x: geo.size.width * 0.28, y: -geo.size.height * 0.20)

                    Circle()
                        .fill(secondaryAccent.opacity(0.18))
                        .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                        .blur(radius: 90)
                        .offset(x: -geo.size.width * 0.34, y: geo.size.height * 0.24)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Tactile Specular Glass Card Modifier & Interactive Scroll Transition

struct PoolTelemetryCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(PoolPalette.abyssalCard.opacity(0.92))
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.06), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .center
                            )
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.16),
                                PoolPalette.aquaGlow.opacity(0.14),
                                Color.white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: Color.black.opacity(0.36), radius: 16, x: 0, y: 8)
    }
}

extension View {
    func poolCard(cornerRadius: CGFloat = 24, padding: CGFloat = 18) -> some View {
        modifier(PoolTelemetryCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func poolScrollMotion() -> some View {
        self.scrollTransition(.interactive, axis: .vertical) { content, phase in
            content
                .scaleEffect(phase.isIdentity ? 1.0 : 0.965)
                .opacity(phase.isIdentity ? 1.0 : 0.84)
                .offset(y: phase.value * 8)
        }
    }
}

// MARK: - Paged Tab Scroll Progress Tracker

extension View {
    @ViewBuilder
    func trackPoolTabProgress(
        index: Int,
        in coordinateSpace: String,
        onProgress: @escaping (CGFloat) -> Void
    ) -> some View {
        if #available(iOS 18.0, *) {
            self.onGeometryChange(for: CGFloat.self) { proxy in
                let width = proxy.size.width
                guard width > 1 else { return -999 }
                let minX = proxy.frame(in: .named(coordinateSpace)).minX
                guard abs(minX) < width else { return -999 }
                return CGFloat(index) - (minX / width)
            } action: { _, progress in
                let maxPage = CGFloat(PoolTab.allCases.count - 1)
                if progress >= -0.25 && progress <= maxPage + 0.25 {
                    onProgress(progress)
                }
            }
        } else {
            self
        }
    }
}

// MARK: - Floating Translucent Glass Pill Tab Bar (Finger-Tracking + Scrubbing + Haptics)

struct FloatingPoolTabBar: View {
    @Binding var selectedTab: PoolTab
    var pageProgress: CGFloat
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var scrubProgress: CGFloat?

    private let tabs = PoolTab.allCases

    private var effectiveProgress: CGFloat {
        let raw = scrubProgress ?? pageProgress
        return min(CGFloat(tabs.count - 1) + 0.12, max(-0.12, raw))
    }

    var body: some View {
        let count = CGFloat(tabs.count)
        GeometryReader { geo in
            let innerWidth = max(1, geo.size.width)
            let slotWidth = innerWidth / count
            let clampedOffset = min(
                innerWidth - slotWidth + 6,
                max(-6, effectiveProgress * slotWidth)
            )
            let stretch: CGFloat = scrubProgress != nil ? 1.06 : 1.0

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [selectedTab.accentColor, selectedTab.secondaryAccentColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: selectedTab.accentColor.opacity(0.45), radius: 12, y: 4)
                    .frame(width: slotWidth, height: geo.size.height)
                    .scaleEffect(x: stretch, y: 1.0)
                    .offset(x: clampedOffset)
                    .animation(
                        scrubProgress != nil
                            ? .interactiveSpring(response: 0.14, dampingFraction: 0.86)
                            : .interactiveSpring(response: 0.24, dampingFraction: 0.80),
                        value: effectiveProgress
                    )

                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        let distance = abs(effectiveProgress - CGFloat(tab.rawValue))
                        let closeness = max(0, 1 - distance)
                        let isSelected = selectedTab == tab

                        Button {
                            guard selectedTab != tab else { return }
                            PoolHaptics.impact(.light, intensity: 0.7)
                            withAnimation(PoolMotion.bouncy) {
                                selectedTab = tab
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 18, weight: closeness > 0.5 ? .bold : .medium))
                                    .symbolEffect(.bounce, value: isSelected)
                                    .scaleEffect(0.96 + 0.12 * closeness)

                                Text(tab.title)
                                    .font(.system(size: 10, weight: closeness > 0.5 ? .bold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .foregroundStyle(closeness > 0.5 ? Color.white : Color.white.opacity(0.55))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tab.title)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
                    .onChanged { value in
                        let rawIndex = (value.location.x / slotWidth) - 0.5
                        let clamped = min(CGFloat(tabs.count - 1), max(0, rawIndex))
                        scrubProgress = clamped
                        let nearest = Int(clamped.rounded())
                        if let target = PoolTab(rawValue: nearest), target != selectedTab {
                            withAnimation(PoolMotion.snappy) {
                                selectedTab = target
                            }
                        }
                    }
                    .onEnded { value in
                        let rawIndex = (value.location.x / slotWidth) - 0.5
                        let nearest = Int(min(CGFloat(tabs.count - 1), max(0, rawIndex)).rounded())
                        if let target = PoolTab(rawValue: nearest), target != selectedTab {
                            withAnimation(PoolMotion.bouncy) {
                                selectedTab = target
                            }
                        }
                        withAnimation(PoolMotion.bouncy) {
                            scrubProgress = nil
                        }
                    }
            )
        }
        .frame(height: 54)
        .padding(6)
        .frame(maxWidth: horizontalSizeClass == .regular ? 440 : .infinity)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.52), radius: 24, x: 0, y: 12)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}

// MARK: - Swipe-to-Delete Card (Haptic Thresholds, ScrollView-Friendly)

struct SwipeToDeleteCard<Content: View>: View {
    let itemID: String
    var cornerRadius: CGFloat = 22
    @Binding var activeSwipeID: String?
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var offset: CGFloat = 0
    @State private var dragStartOffset: CGFloat = 0
    @State private var isHorizontalDrag: Bool?
    @State private var didFireFullSwipeHaptic = false
    @State private var isDeleting = false

    private let revealWidth: CGFloat = 86
    private let fullSwipeThreshold: CGFloat = 168

    private var deleteButtonWidth: CGFloat {
        max(revealWidth, -offset - 10)
    }

    private var revealProgress: Double {
        min(1.0, max(0.0, Double(-offset) / 44.0))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -2 || isDeleting {
                Button(role: .destructive) {
                    performDelete()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 18, weight: .bold))
                            .scaleEffect(offset <= -fullSwipeThreshold ? 1.18 : 1.0)
                        Text(NSLocalizedString("action.delete", comment: ""))
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: deleteButtonWidth)
                    .frame(maxHeight: .infinity)
                    .background(
                        LinearGradient(
                            colors: [Color(poolHex: "#FF453A"), Color(poolHex: "#DC2626")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    .opacity(revealProgress)
                }
                .buttonStyle(.plain)
                .animation(.spring(response: 0.22, dampingFraction: 0.72), value: offset <= -fullSwipeThreshold)
            }

            content()
                .overlay {
                    if offset < -4 {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { closeSwipe() }
                    }
                }
                .offset(x: offset)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 14, coordinateSpace: .local)
                        .onChanged { value in
                            let dx = value.translation.width
                            let dy = value.translation.height

                            if isHorizontalDrag == nil {
                                if abs(dx) > abs(dy) * 1.25 {
                                    isHorizontalDrag = true
                                    dragStartOffset = offset
                                    if activeSwipeID != itemID {
                                        activeSwipeID = itemID
                                    }
                                } else {
                                    isHorizontalDrag = false
                                    return
                                }
                            }

                            guard isHorizontalDrag == true else { return }

                            var proposed = dragStartOffset + dx
                            if proposed > 0 {
                                proposed = 0
                            } else if proposed < -240 {
                                proposed = -240 + (proposed + 240) * 0.25
                            }
                            offset = proposed

                            if proposed <= -fullSwipeThreshold && !didFireFullSwipeHaptic {
                                didFireFullSwipeHaptic = true
                                PoolHaptics.impact(.rigid, intensity: 0.95)
                            } else if proposed > -fullSwipeThreshold && didFireFullSwipeHaptic {
                                didFireFullSwipeHaptic = false
                                PoolHaptics.impact(.soft, intensity: 0.6)
                            }
                        }
                        .onEnded { value in
                            defer { isHorizontalDrag = nil }
                            guard isHorizontalDrag == true else { return }

                            let predictedX = dragStartOffset + value.predictedEndTranslation.width
                            if offset <= -fullSwipeThreshold || (offset <= -118 && predictedX <= -220) {
                                performDelete()
                            } else if offset <= -revealWidth * 0.5 || (dragStartOffset == 0 && predictedX <= -revealWidth) {
                                withAnimation(PoolMotion.snappy) {
                                    offset = -revealWidth
                                    activeSwipeID = itemID
                                }
                                PoolHaptics.selection()
                            } else {
                                closeSwipe()
                            }
                            didFireFullSwipeHaptic = false
                        }
                )
        }
        .onChange(of: activeSwipeID) { _, newID in
            if newID != itemID && offset != 0 && !isDeleting {
                withAnimation(PoolMotion.snappy) {
                    offset = 0
                }
            }
        }
    }

    private func closeSwipe() {
        withAnimation(PoolMotion.snappy) {
            offset = 0
            if activeSwipeID == itemID {
                activeSwipeID = nil
            }
        }
    }

    private func performDelete() {
        guard !isDeleting else { return }
        isDeleting = true
        PoolHaptics.notify(.warning)
        withAnimation(PoolMotion.snappy) {
            offset = -420
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 140_000_000)
            if activeSwipeID == itemID {
                activeSwipeID = nil
            }
            onDelete()
        }
    }
}
