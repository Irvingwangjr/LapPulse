import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ShareableSwimCard: Transferable {
    let pngData: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            item.pngData
        }
    }
}

/// Gallery-Grade 4:5 OLED Obsidian Swim Poster (1080×1350 @3x ImageRenderer Output)
struct SwimShareCardGraphic: View {
    let session: SwimSession
    let metrics: SwimSessionMetrics
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let isPR: Bool

    private var lapBars: [Double] {
        let paces = metrics.activeLaps.prefix(28).compactMap { $0.paceSecondsPer100(unit: unit) }
        guard let minP = paces.min(), let maxP = paces.max(), maxP > minP else {
            return paces.map { _ in 0.65 }
        }
        // Faster pace (lower seconds) -> taller precision bar
        return paces.map { p in
            let norm = 1.0 - ((p - minP) / max(1.0, maxP - minP))
            return 0.24 + norm * 0.76
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(poolHex: "#000000"), Color(poolHex: "#090D14")],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [PoolPalette.aquaGlow.opacity(0.11), Color.clear],
                center: UnitPoint(x: 0.86, y: 0.08),
                startRadius: 8,
                endRadius: 230
            )

            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LAPPULSE")
                            .font(.system(size: 11, weight: .heavy))
                            .tracking(2.6)
                            .foregroundStyle(.white)
                        Text(session.startDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.46))
                    }
                    Spacer()
                    if isPR {
                        Text("NEW PR")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(PoolPalette.goldPR)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(PoolPalette.goldPR.opacity(0.14), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.goldPR.opacity(0.32), lineWidth: 0.5))
                    } else {
                        Text(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.74))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.07), in: Capsule())
                            .overlay(Capsule().strokeBorder(PoolPalette.hairline, lineWidth: 0.5))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(metrics.primaryStroke.tintColor)
                            .frame(width: 6, height: 6)
                        Text(metrics.primaryStroke.localizedTitle.uppercased())
                            .font(.system(size: 10.5, weight: .semibold))
                            .tracking(1.4)
                            .foregroundStyle(.white.opacity(0.55))
                    }

                    Text(unit.formatDistance(metrics.totalDistanceMeters))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .tracking(-1.0)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)
                }

                Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                // Open 3-Column Hairline Telemetry (Zero Nested Boxes)
                HStack(spacing: 0) {
                    posterStat(
                        label: NSLocalizedString("metric.active_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(metrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)",
                        color: PoolPalette.aquaGlow
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                    posterStat(
                        label: "SWOLF",
                        value: metrics.averageSwolf.map { String(format: "%.0f ↓", $0) } ?? "—",
                        color: PoolPalette.mintLane
                    )
                    Rectangle().fill(PoolPalette.hairline).frame(width: 0.5, height: 32).padding(.horizontal, 10)
                    posterStat(
                        label: NSLocalizedString("metric.active_time", comment: ""),
                        value: SwimFormatters.formatDuration(metrics.activeDurationSeconds),
                        color: .white
                    )
                }

                if !lapBars.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(NSLocalizedString("share.rhythm_strip", comment: ""))
                            .font(.system(size: 9.5, weight: .semibold))
                            .tracking(1.4)
                            .foregroundStyle(.white.opacity(0.42))

                        HStack(alignment: .bottom, spacing: 3.5) {
                            ForEach(Array(lapBars.enumerated()), id: \.offset) { _, h in
                                Capsule()
                                    .fill(h > 0.78 ? Color.white : PoolPalette.aquaGlow.opacity(0.78))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: max(8, 60 * h))
                            }
                        }
                        .frame(height: 62, alignment: .bottom)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(PoolPalette.hairline, lineWidth: 0.5)
                    )
                }

                Spacer(minLength: 2)

                HStack(spacing: 10) {
                    if let hr = session.averageHeartRate {
                        HStack(spacing: 4) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(Color(poolHex: "#FDA4AF"))
                            Text("\(Int(hr.rounded())) bpm")
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.76))
                        }
                    }
                    Spacer()
                    Text(String(
                        format: NSLocalizedString("share.channel_progress", comment: ""),
                        records.englishChannelPercent
                    ))
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.48))
                }

                Text(NSLocalizedString("share.watermark", comment: ""))
                    .font(.system(size: 10, weight: .medium))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.36))
            }
            .padding(24)
        }
        .frame(width: 360, height: 450)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
        )
    }

    private func posterStat(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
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
}

struct SwimShareCardSheet: View {
    @Environment(\.dismiss) private var dismiss

    let session: SwimSession
    let metrics: SwimSessionMetrics
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let isPR: Bool

    @State private var renderedUIImage: UIImage?
    @State private var shareableCard: ShareableSwimCard?

    private var graphic: SwimShareCardGraphic {
        SwimShareCardGraphic(
            session: session,
            metrics: metrics,
            records: records,
            unit: unit,
            isPR: isPR
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        graphic
                            .scaleEffect(0.95)

                        if let shareableCard, let renderedUIImage {
                            ShareLink(
                                item: shareableCard,
                                preview: SharePreview(
                                    NSLocalizedString("share.card_title", comment: ""),
                                    image: Image(uiImage: renderedUIImage)
                                )
                            ) {
                                Label(NSLocalizedString("share.cta", comment: ""), systemImage: "square.and.arrow.up")
                                    .font(.headline.bold())
                                    .foregroundStyle(PoolPalette.abyssalBase)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(BouncyButtonStyle(scale: 0.97))
                            .padding(.horizontal, 20)
                        } else {
                            ProgressView().tint(.white).padding()
                        }
                    }
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle(NSLocalizedString("share.card_title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("action.done", comment: "")) { dismiss() }
                        .foregroundStyle(.white.opacity(0.82))
                        .accessibilityIdentifier("shareCardDoneButton")
                }
            }
            .task {
                renderImage()
            }
        }
        .trackLapScreenDwell("share_card")
        .preferredColorScheme(.dark)
    }

    @MainActor
    private func renderImage() {
        let renderer = ImageRenderer(content: graphic)
        renderer.scale = 3.0
        if let img = renderer.uiImage, let data = img.pngData() {
            renderedUIImage = img
            shareableCard = ShareableSwimCard(pngData: data)
        }
    }
}
