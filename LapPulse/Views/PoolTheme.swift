import SwiftUI

enum PoolPalette {
    static let deepOcean = Color(poolHex: "#031D38")
    static let poolBlue = Color(poolHex: "#0284C7")
    static let aquaGlow = Color(poolHex: "#06B6D4")
    static let mintLane = Color(poolHex: "#10B981")
    static let goldPR = Color(poolHex: "#F59E0B")
}

struct PoolBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(poolHex: "#020E1D"), Color(poolHex: "#062038"), Color(poolHex: "#031426")]
                    : [Color(poolHex: "#ECFAFF"), Color(poolHex: "#F4FAFD"), Color(poolHex: "#E6F4FA")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(PoolPalette.aquaGlow.opacity(colorScheme == .dark ? 0.16 : 0.12))
                .frame(width: 280, height: 280)
                .blur(radius: 68)
                .offset(x: 130, y: -260)
                .ignoresSafeArea()

            Circle()
                .fill(PoolPalette.poolBlue.opacity(colorScheme == .dark ? 0.14 : 0.08))
                .frame(width: 240, height: 240)
                .blur(radius: 64)
                .offset(x: -140, y: 240)
                .ignoresSafeArea()
        }
    }
}

struct PoolTelemetryCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 22
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(colorScheme == .dark ? Color(poolHex: "#0A2540").opacity(0.86) : Color.white.opacity(0.92))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark
                            ? PoolPalette.aquaGlow.opacity(0.20)
                            : PoolPalette.poolBlue.opacity(0.12),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: colorScheme == .dark
                    ? Color.black.opacity(0.28)
                    : PoolPalette.deepOcean.opacity(0.06),
                radius: 12,
                y: 5
            )
    }
}

extension View {
    func poolCard(cornerRadius: CGFloat = 22, padding: CGFloat = 16) -> some View {
        modifier(PoolTelemetryCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
