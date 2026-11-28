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

/// Privacy-safe 4:5 Deep-Pool Session Share Card (pure SwiftUI bars for crisp 1080x1350 @3x ImageRenderer output).
struct SwimShareCardGraphic: View {
    let session: SwimSession
    let metrics: SwimSessionMetrics
    let records: SwimPersonalRecords
    let unit: SwimUnitSystem
    let isPR: Bool

    private var lapBars: [Double] {
        let paces = metrics.activeLaps.prefix(24).compactMap { $0.paceSecondsPer100(unit: unit) }
        guard let minP = paces.min(), let maxP = paces.max(), maxP > minP else {
            return paces.map { _ in 0.65 }
        }
        // Faster pace (lower seconds) -> taller bar!
        return paces.map { p in
            let norm = 1.0 - ((p - minP) / max(1.0, maxP - minP))
            return 0.28 + norm * 0.72
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(poolHex: "#021124"),
                    Color(poolHex: "#033B6B"),
                    Color(poolHex: "#0284C7")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(poolHex: "#22D3EE").opacity(0.28))
                .frame(width: 240, height: 240)
                .blur(radius: 52)
                .offset(x: 110, y: -150)

            Circle()
                .fill(Color(poolHex: "#10B981").opacity(0.22))
                .frame(width: 200, height: 200)
                .blur(radius: 54)
                .offset(x: -110, y: 170)

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LapPulse")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(session.startDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.76))
                    }
                    Spacer()
                    if isPR {
                        Label("NEW PR", systemImage: "trophy.fill")
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(PoolPalette.goldPR, in: Capsule())
                            .foregroundStyle(.white)
                    } else {
                        Text(session.isOpenWater ? NSLocalizedString("pool.open_water", comment: "") : unit.formatShortPoolLength(session.poolLengthMeters))
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.18), in: Capsule())
                            .foregroundStyle(.white)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(metrics.primaryStroke.localizedTitle.uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(Color(poolHex: "#A5F3FC"))
                    Text(unit.formatDistance(metrics.totalDistanceMeters))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                HStack(spacing: 10) {
                    cardStat(
                        label: NSLocalizedString("metric.active_pace", comment: ""),
                        value: "\(SwimFormatters.formatPace(metrics.activePacePer100(unit: unit)))\(unit.paceUnitLabel)"
                    )
                    cardStat(
                        label: "SWOLF",
                        value: metrics.averageSwolf.map { String(format: "%.0f", $0) } ?? "—"
                    )
                    cardStat(
                        label: NSLocalizedString("metric.active_time", comment: ""),
                        value: SwimFormatters.formatDuration(metrics.activeDurationSeconds)
                    )
                }

                if !lapBars.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(NSLocalizedString("share.rhythm_strip", comment: ""))
                            .font(.caption2.bold())
                            .foregroundStyle(.white.opacity(0.78))

                        HStack(alignment: .bottom, spacing: 4) {
                            ForEach(Array(lapBars.enumerated()), id: \.offset) { _, h in
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(poolHex: "#67E8F9"), Color(poolHex: "#34D399")],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(maxWidth: .infinity)
                                    .frame(height: max(10, 62 * h))
                            }
                        }
                        .frame(height: 64, alignment: .bottom)
                    }
                    .padding(14)
                    .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                HStack(spacing: 10) {
                    if let hr = session.averageHeartRate {
                        Label("\(Int(hr.rounded())) bpm", systemImage: "heart.fill")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(Color(poolHex: "#FDA4AF"))
                    }
                    Spacer()
                    Text(String(
                        format: NSLocalizedString("share.channel_progress", comment: ""),
                        records.englishChannelPercent
                    ))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(poolHex: "#A5F3FC"))
                }

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .font(.caption2)
                    Text(NSLocalizedString("share.watermark", comment: ""))
                        .font(.caption2.weight(.medium))
                }
                .foregroundStyle(.white.opacity(0.72))
            }
            .padding(24)
        }
        .frame(width: 360, height: 450)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
        )
    }

    private func cardStat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                    VStack(spacing: 18) {
                        graphic
                            .shadow(color: PoolPalette.deepOcean.opacity(0.35), radius: 20, y: 10)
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
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(
                                        LinearGradient(
                                            colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    )
                            }
                            .padding(.horizontal, 20)
                        } else {
                            ProgressView().padding()
                        }
                    }
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle(NSLocalizedString("share.card_title", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("action.cancel", comment: "")) { dismiss() }
                }
            }
            .task {
                renderImage()
            }
        }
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
