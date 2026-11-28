import CoreHaptics
import Observation
import SwiftUI
import UIKit

// MARK: - Isolated Observable Pager Progress (Prevents Full-Tree Re-Renders During 120Hz Swipes!)

@MainActor
@Observable
final class PoolTabPagerState {
    var progress: CGFloat = 0
}

// MARK: - App Tabs (Full-Screen Horizontal Swipe + Machined Glass Pill)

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
        case .log: return Color(poolHex: "#3B82F6")
        case .records: return PoolPalette.goldPR
        case .settings: return Color(poolHex: "#64748B")
        }
    }

    var secondaryAccentColor: Color {
        switch self {
        case .hub: return PoolPalette.aquaGlow
        case .log: return PoolPalette.aquaGlow
        case .records: return PoolPalette.mintLane
        case .settings: return PoolPalette.poolBlue
        }
    }
}

// MARK: - Apple Keynote / Watch Ultra Quiet-Luxury Palette

enum PoolPalette {
    static let abyssalBase = Color(poolHex: "#000000")
    static let abyssalCard = Color(poolHex: "#0E1218")
    static let abyssalElevated = Color(poolHex: "#151B24")
    static let deepOcean = Color(poolHex: "#08121E")

    static let poolBlue = Color(poolHex: "#0A84FF")
    static let aquaGlow = Color(poolHex: "#5AC8FA")
    static let mintLane = Color(poolHex: "#30D158")
    static let goldPR = Color(poolHex: "#E5C07B")
    static let coralAlert = Color(poolHex: "#FF453A")
}

// MARK: - Centralized Apple Spring Motion Tokens

enum PoolMotion {
    static let snappy = Animation.spring(response: 0.30, dampingFraction: 0.82)
    static let bouncy = Animation.spring(response: 0.42, dampingFraction: 0.74)
    static let gentle = Animation.spring(response: 0.56, dampingFraction: 0.88)
}

// MARK: - CoreHaptics Kinetic & Ratchet Engine + Cached Haptic Generators (Zero Alloc Lag!)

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
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private static let rigidGen = UIImpactFeedbackGenerator(style: .rigid)
    private static let softGen = UIImpactFeedbackGenerator(style: .soft)
    private static let selectionGen = UISelectionFeedbackGenerator()
    private static let notificationGen = UINotificationFeedbackGenerator()

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium, intensity: CGFloat = 1.0) {
        let gen: UIImpactFeedbackGenerator
        switch style {
        case .light: gen = lightGen
        case .rigid: gen = rigidGen
        case .soft: gen = softGen
        default: gen = mediumGen
        }
        gen.impactOccurred(intensity: intensity)
    }

    static func selection() {
        selectionGen.selectionChanged()
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notificationGen.notificationOccurred(type)
    }
}

// MARK: - Tactile Bouncy Button Style

struct BouncyButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.965

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - Subtle Breathing Precision Pulse Dot

struct PoolPulseDot: View {
    let color: Color
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(
                Circle()
                    .stroke(color.opacity(0.35), lineWidth: 2.5)
                    .frame(width: size + 4, height: size + 4)
            )
    }
}

// MARK: - Zero-Blur 120FPS OLED Ambient Backdrop (Pure GPU RadialGradients — 100× Faster than .blur(120)!)

struct PoolBackdrop: View {
    var accent: Color = PoolPalette.poolBlue
    var secondaryAccent: Color = PoolPalette.aquaGlow

    var body: some View {
        ZStack {
            Color(poolHex: "#000000")
                .ignoresSafeArea()

            // Pure shader RadialGradients — ZERO off-screen Gaussian blur render passes!
            RadialGradient(
                colors: [accent.opacity(0.16), accent.opacity(0.04), Color.clear],
                center: UnitPoint(x: 0.85, y: 0.04),
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            RadialGradient(
                colors: [secondaryAccent.opacity(0.10), secondaryAccent.opacity(0.02), Color.clear],
                center: UnitPoint(x: 0.12, y: 0.78),
                startRadius: 10,
                endRadius: 300
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Machined Titanium Obsidian Card Modifier (Zero Shadow Overdraw on OLED Black!)

struct PoolTelemetryCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(poolHex: "#121720"), PoolPalette.abyssalCard],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.15),
                                Color.white.opacity(0.06),
                                Color.white.opacity(0.03)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.65
                    )
            )
    }
}

extension View {
    func poolCard(cornerRadius: CGFloat = 24, padding: CGFloat = 18) -> some View {
        modifier(PoolTelemetryCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    /// Lightweight no-offscreen-pass scroll polish (avoids 120Hz layer re-rasterization jank)
    func poolScrollMotion() -> some View {
        self
    }
}

// MARK: - Paged Tab Scroll Progress Tracker (Mutates Isolated PoolTabPagerState Only!)

extension View {
    @ViewBuilder
    func trackPoolTabProgress(
        index: Int,
        in coordinateSpace: String,
        pagerState: PoolTabPagerState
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
                    // Snap tiny floating jitter to avoid needless updates
                    if abs(pagerState.progress - progress) > 0.004 {
                        pagerState.progress = progress
                    }
                }
            }
        } else {
            self
        }
    }
}

// MARK: - Floating Obsidian Frosted Glass Pill Tab Bar (Reads Isolated pagerState for Locked 120FPS!)

struct FloatingPoolTabBar: View {
    @Binding var selectedTab: PoolTab
    let pagerState: PoolTabPagerState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var scrubProgress: CGFloat?

    private let tabs = PoolTab.allCases

    private var effectiveProgress: CGFloat {
        let raw = scrubProgress ?? pagerState.progress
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
            let stretch: CGFloat = scrubProgress != nil ? 1.05 : 1.0

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.20),
                                Color.white.opacity(0.11)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.6)
                    )
                    .frame(width: slotWidth, height: geo.size.height)
                    .scaleEffect(x: stretch, y: 1.0)
                    .offset(x: clampedOffset)

                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        let distance = abs(effectiveProgress - CGFloat(tab.rawValue))
                        let closeness = max(0, 1 - distance)
                        let isSelected = selectedTab == tab

                        Button {
                            guard selectedTab != tab else { return }
                            PoolHaptics.impact(.light, intensity: 0.65)
                            withAnimation(PoolMotion.snappy) {
                                selectedTab = tab
                                pagerState.progress = CGFloat(tab.rawValue)
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 17.5, weight: closeness > 0.5 ? .semibold : .regular))
                                    .scaleEffect(0.96 + 0.08 * closeness)

                                Text(tab.title)
                                    .font(.system(size: 10, weight: closeness > 0.5 ? .semibold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .foregroundStyle(
                                closeness > 0.5 ? PoolPalette.aquaGlow : Color.white.opacity(0.46)
                            )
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
                            withAnimation(PoolMotion.snappy) {
                                selectedTab = target
                            }
                        }
                        withAnimation(PoolMotion.snappy) {
                            scrubProgress = nil
                            pagerState.progress = CGFloat(selectedTab.rawValue)
                        }
                    }
            )
        }
        .frame(height: 54)
        .padding(5)
        .frame(maxWidth: horizontalSizeClass == .regular ? 440 : .infinity)
        .background(
            ZStack {
                Capsule().fill(Color(poolHex: "#0B0E14").opacity(0.84))
                Capsule().fill(.ultraThinMaterial)
            }
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
        .padding(.horizontal, 18)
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
