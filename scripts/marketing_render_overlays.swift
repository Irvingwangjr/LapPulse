#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders crisp 1080x1920 PNG overlays (hook backdrop, timed safe-zone caption pills, and AppIcon CTA end-card)
// using native macOS SF Pro / PingFang typography — zero ffmpeg drawtext dependency.

struct CaptionSpec: Decodable {
    let index: Int
    let text: String
    let y: Double
}

struct RenderSpec: Decodable {
    let width: Int
    let height: Int
    let outDir: String
    let appIconPath: String
    let cta: String
    let captions: [CaptionSpec]
}

guard CommandLine.arguments.count >= 2 else {
    fputs("usage: marketing_render_overlays.swift <spec.json>\n", stderr)
    exit(1)
}

let specData = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let spec = try JSONDecoder().decode(RenderSpec.self, from: specData)
let outDir = URL(fileURLWithPath: spec.outDir)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let W = CGFloat(spec.width)
let H = CGFloat(spec.height)

func savePNG(_ image: NSImage, to url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "OverlayRender", code: 1)
    }
    try data.write(to: url)
}

/// Renders into a standard unflipped AppKit bitmap (y=0 at bottom) so NSAttributedString & NSImage draw right-side up.
/// Helper `fromTop(_ yTop: CGFloat)` converts top-down video coordinates cleanly.
func makeImage(size: CGSize, draw: (CGContext) -> Void) -> NSImage {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width),
        pixelsHigh: Int(size.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    draw(nsCtx.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    let img = NSImage(size: size)
    img.addRepresentation(rep)
    return img
}

func drawPoolBackdrop(in cg: CGContext) {
    cg.setFillColor(NSColor(calibratedRed: 0.015, green: 0.025, blue: 0.045, alpha: 1.0).cgColor)
    cg.fill(CGRect(x: 0, y: 0, width: W, height: H))

    let cs = CGColorSpaceCreateDeviceRGB()
    let aqua = NSColor(calibratedRed: 56/255, green: 189/255, blue: 248/255, alpha: 0.20).cgColor
    let clear = NSColor(calibratedRed: 56/255, green: 189/255, blue: 248/255, alpha: 0.0).cgColor
    if let grad = CGGradient(colorsSpace: cs, colors: [aqua, clear] as CFArray, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: W * 0.78, y: H * 0.86),
            startRadius: 0,
            endCenter: CGPoint(x: W * 0.78, y: H * 0.86),
            endRadius: W * 0.88,
            options: []
        )
    }
    let blue = NSColor(calibratedRed: 10/255, green: 132/255, blue: 255/255, alpha: 0.14).cgColor
    if let grad2 = CGGradient(colorsSpace: cs, colors: [blue, clear] as CFArray, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            grad2,
            startCenter: CGPoint(x: W * 0.22, y: H * 0.38),
            startRadius: 0,
            endCenter: CGPoint(x: W * 0.22, y: H * 0.38),
            endRadius: W * 0.78,
            options: []
        )
    }
}

/// Draws centered text at `centerTop` (where y=0 is TOP of the 1080x1920 video frame).
func drawAttributedText(
    _ text: String,
    fontSize: CGFloat,
    weight: NSFont.Weight,
    color: NSColor,
    maxWidth: CGFloat,
    centerTop: CGPoint,
    withPill: Bool
) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineBreakMode = .byWordWrapping
    para.lineSpacing = 6

    let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para
    ]
    let nsStr = NSAttributedString(string: text, attributes: attrs)
    let bounds = nsStr.boundingRect(
        with: CGSize(width: maxWidth, height: 420),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    let textW = ceil(bounds.width)
    let textH = ceil(bounds.height)
    let centerYMac = H - centerTop.y

    if withPill {
        let padX: CGFloat = 34
        let padY: CGFloat = 18
        let pillW = min(maxWidth + padX * 2, textW + padX * 2)
        let pillH = textH + padY * 2
        let pillRect = CGRect(x: centerTop.x - pillW / 2, y: centerYMac - pillH / 2, width: pillW, height: pillH)
        let path = NSBezierPath(roundedRect: pillRect, xRadius: 26, yRadius: 26)
        NSColor(calibratedRed: 0.045, green: 0.065, blue: 0.10, alpha: 0.90).setFill()
        path.fill()
        NSColor(calibratedRed: 56/255, green: 189/255, blue: 248/255, alpha: 0.36).setStroke()
        path.lineWidth = 2.0
        path.stroke()
    }

    let drawRect = CGRect(x: centerTop.x - textW / 2, y: centerYMac - textH / 2, width: textW, height: textH)
    nsStr.draw(in: drawRect)
}

// 1. Dark aquatic backdrop
let backdropImg = makeImage(size: CGSize(width: W, height: H)) { cg in
    drawPoolBackdrop(in: cg)
}
try savePNG(backdropImg, to: outDir.appendingPathComponent("backdrop.png"))

// 2. Timed caption overlays (right-side clearance when y >= 0.33 so TikTok/Xiaohongshu icons never overlap)
for cap in spec.captions {
    let img = makeImage(size: CGSize(width: W, height: H)) { _ in
        let cyTop = CGFloat(cap.y) * H
        let safeMaxW: CGFloat = cap.y >= 0.33 ? W * 0.72 : W * 0.82
        let cx: CGFloat = cap.y >= 0.33 ? W * 0.45 : W * 0.50
        drawAttributedText(
            cap.text,
            fontSize: 44,
            weight: .bold,
            color: .white,
            maxWidth: safeMaxW,
            centerTop: CGPoint(x: cx, y: cyTop),
            withPill: true
        )
    }
    try savePNG(img, to: outDir.appendingPathComponent(String(format: "caption_%02d.png", cap.index)))
}

// 3. Sleek LapPulse AppIcon CTA End-Card
let endcardImg = makeImage(size: CGSize(width: W, height: H)) { cg in
    drawPoolBackdrop(in: cg)

    let iconSize: CGFloat = 220
    let iconTopY: CGFloat = H * 0.31
    let iconRectMac = CGRect(x: (W - iconSize) / 2, y: H - iconTopY - iconSize, width: iconSize, height: iconSize)
    if let iconNS = NSImage(contentsOfFile: spec.appIconPath) {
        cg.saveGState()
        let clip = NSBezierPath(roundedRect: iconRectMac, xRadius: 50, yRadius: 50)
        clip.addClip()
        iconNS.draw(in: iconRectMac)
        cg.restoreGState()

        let border = NSBezierPath(roundedRect: iconRectMac, xRadius: 50, yRadius: 50)
        NSColor(calibratedRed: 56/255, green: 189/255, blue: 248/255, alpha: 0.45).setStroke()
        border.lineWidth = 3.0
        border.stroke()
    }

    drawAttributedText(
        "LapPulse",
        fontSize: 72,
        weight: .bold,
        color: .white,
        maxWidth: W * 0.80,
        centerTop: CGPoint(x: W / 2, y: H * 0.485),
        withPill: false
    )

    if !spec.cta.isEmpty {
        drawAttributedText(
            spec.cta,
            fontSize: 38,
            weight: .semibold,
            color: NSColor(calibratedRed: 56/255, green: 189/255, blue: 248/255, alpha: 1.0),
            maxWidth: W * 0.78,
            centerTop: CGPoint(x: W / 2, y: H * 0.565),
            withPill: true
        )
    }
}
try savePNG(endcardImg, to: outDir.appendingPathComponent("endcard.png"))
print("Rendered \(spec.captions.count) captions + backdrop + endcard into \(spec.outDir)")
