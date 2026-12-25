#!/usr/bin/env swift
import AppKit
import CoreGraphics

// Generates a crisp, native macOS .icns file (and optional preview PNG) with zero external assets.
let args = CommandLine.arguments
var outputPath = "/tmp/AppIcon.icns"
var pngOutputPath: String?
var pngSize = 512

var i = 1
while i < args.count {
    switch args[i] {
    case "--png":
        if i + 1 < args.count {
            pngOutputPath = args[i + 1]
            i += 2
            if i < args.count, let parsed = Int(args[i]), parsed >= 32, parsed <= 2048 {
                pngSize = parsed
                i += 1
            }
        } else {
            i += 1
        }
    default:
        outputPath = args[i]
        i += 1
    }
}

let icnsEntries: [(ostype: String, px: Int)] = [
    ("icp4", 16),   // 16x16
    ("icp5", 32),   // 32x32
    ("ic11", 32),   // 16x16@2x
    ("ic12", 64),   // 32x32@2x
    ("ic07", 128),  // 128x128
    ("ic13", 256),  // 128x128@2x
    ("ic08", 256),  // 256x256
    ("ic14", 512),  // 256x256@2x
    ("ic09", 512),  // 512x512
    ("ic10", 1024)  // 512x512@2x
]

func renderIconPNG(size: Int) -> Data? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let inset = s * 0.085
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let bgPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle outer elevation shadow for Apple-style floating squircle feel
    if size >= 64 {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.018),
            blur: s * 0.045,
            color: CGColor(colorSpace: colorSpace, components: [0.02, 0.04, 0.12, 0.38])!
        )
        ctx.addPath(bgPath)
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.06, 0.10, 0.22, 1.0])!)
        ctx.fillPath()
        ctx.restoreGState()
    }

    // Main squircle surface with refined midnight-indigo to sapphire-sky gradient
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(colorSpace: colorSpace, components: [0.05, 0.08, 0.18, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.10, 0.21, 0.45, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.16, 0.45, 0.80, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.24, 0.62, 0.92, 1.0])!
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.40, 0.78, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
            options: []
        )
    }

    // Soft atmospheric radial sheen near lower-right to give glass depth
    let glowColors = [
        CGColor(colorSpace: colorSpace, components: [0.46, 0.82, 1.0, 0.34])!,
        CGColor(colorSpace: colorSpace, components: [0.46, 0.82, 1.0, 0.0])!
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: cardRect.maxX - cardRect.width * 0.22, y: cardRect.minY + cardRect.height * 0.24),
            startRadius: 0,
            endCenter: CGPoint(x: cardRect.maxX - cardRect.width * 0.22, y: cardRect.minY + cardRect.height * 0.24),
            endRadius: cardRect.width * 0.65,
            options: []
        )
    }

    // Frosted translucent menu bar strip at top of display
    let menuBarH = cardRect.height * 0.205
    let menuBarRect = CGRect(x: cardRect.minX, y: cardRect.maxY - menuBarH, width: cardRect.width, height: menuBarH)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.16])!)
    ctx.fill(menuBarRect)

    // Hairline separator beneath menu bar
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.22])!)
    ctx.fill(CGRect(x: cardRect.minX, y: menuBarRect.minY, width: cardRect.width, height: max(1.0, s * 0.004)))

    // Minimal decorative status glyphs on right & left of menu bar (visible at >=64px)
    if size >= 64 {
        let dotH = menuBarH * 0.26
        let rightDotW = cardRect.width * 0.095
        let barY = menuBarRect.midY - dotH / 2
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.52])!)
        let rightPill = CGPath(
            roundedRect: CGRect(x: cardRect.maxX - cardRect.width * 0.17, y: barY, width: rightDotW, height: dotH),
            cornerWidth: dotH * 0.5, cornerHeight: dotH * 0.5, transform: nil
        )
        ctx.addPath(rightPill)
        ctx.fillPath()

        let leftPill = CGPath(
            roundedRect: CGRect(x: cardRect.minX + cardRect.width * 0.09, y: barY, width: cardRect.width * 0.12, height: dotH),
            cornerWidth: dotH * 0.5, cornerHeight: dotH * 0.5, transform: nil
        )
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.34])!)
        ctx.addPath(leftPill)
        ctx.fillPath()
    }

    // Physical camera notch silhouette centered at top
    let notchW = cardRect.width * 0.35
    let notchH = menuBarH * 0.94
    let notchRect = CGRect(
        x: cardRect.midX - notchW / 2,
        y: cardRect.maxY - notchH,
        width: notchW,
        height: notchH + cornerRadius * 0.30
    )
    let notchPath = CGPath(roundedRect: notchRect, cornerWidth: s * 0.048, cornerHeight: s * 0.048, transform: nil)
    ctx.saveGState()
    if size >= 64 {
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.008),
            blur: s * 0.02,
            color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.45])!
        )
    }
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.035, 0.045, 0.08, 1.0])!)
    ctx.addPath(notchPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Subtle camera housing & optical sapphire glint
    let housingR = max(1.5, s * 0.025)
    let lensCenter = CGPoint(x: cardRect.midX, y: cardRect.maxY - notchH * 0.54)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.12, 0.16, 0.25, 0.95])!)
    ctx.fillEllipse(in: CGRect(x: lensCenter.x - housingR, y: lensCenter.y - housingR, width: housingR * 2, height: housingR * 2))

    let lensR = max(1.0, s * 0.015)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.30, 0.68, 1.0, 0.85])!)
    ctx.fillEllipse(in: CGRect(x: lensCenter.x - lensR, y: lensCenter.y - lensR, width: lensR * 2, height: lensR * 2))

    // Subtle indicator chevron pointing down from the notch to the revealed tray
    if size >= 64 {
        let chevronW = cardRect.width * 0.075
        let chevronH = cardRect.height * 0.032
        let chevronY = cardRect.maxY - notchH - cardRect.height * 0.075
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.58])!)
        ctx.setLineWidth(max(1.5, s * 0.014))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: cardRect.midX - chevronW / 2, y: chevronY + chevronH))
        ctx.addLine(to: CGPoint(x: cardRect.midX, y: chevronY))
        ctx.addLine(to: CGPoint(x: cardRect.midX + chevronW / 2, y: chevronY + chevronH))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Elevated frosted white floating tray below the notch
    let pillW = cardRect.width * 0.78
    let pillH = cardRect.height * 0.29
    let pillRect = CGRect(
        x: cardRect.midX - pillW / 2,
        y: cardRect.midY - pillH * 0.78,
        width: pillW,
        height: pillH
    )
    let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.40, cornerHeight: pillH * 0.40, transform: nil)

    ctx.saveGState()
    if size >= 32 {
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.022),
            blur: s * 0.05,
            color: CGColor(colorSpace: colorSpace, components: [0.02, 0.05, 0.14, 0.42])!
        )
    }
    ctx.addPath(pillPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.97, 0.985, 1.0, 0.95])!)
    ctx.fillPath()
    ctx.restoreGState()

    // Crisp rim highlight on the floating tray
    ctx.addPath(pillPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.85])!)
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.strokePath()

    // 4 refined gradient macOS-style app tiles inside the tray
    let tilePalettes: [(top: [CGFloat], bottom: [CGFloat])] = [
        ([1.00, 0.67, 0.22, 1.0], [0.95, 0.44, 0.12, 1.0]), // Amber
        ([0.24, 0.85, 0.52, 1.0], [0.11, 0.66, 0.38, 1.0]), // Emerald
        ([0.27, 0.65, 1.00, 1.0], [0.12, 0.42, 0.94, 1.0]), // Azure
        ([0.72, 0.46, 0.98, 1.0], [0.51, 0.25, 0.88, 1.0])  // Iris
    ]
    let tileSize = pillH * 0.50
    let totalW = CGFloat(tilePalettes.count) * tileSize
    let gap = (pillW - totalW) / CGFloat(tilePalettes.count + 1)

    for (idx, palette) in tilePalettes.enumerated() {
        let x = pillRect.minX + gap + CGFloat(idx) * (tileSize + gap)
        let y = pillRect.midY - tileSize / 2
        let tileRect = CGRect(x: x, y: y, width: tileSize, height: tileSize)
        let tilePath = CGPath(roundedRect: tileRect, cornerWidth: tileSize * 0.28, cornerHeight: tileSize * 0.28, transform: nil)

        ctx.saveGState()
        if size >= 64 {
            ctx.setShadow(
                offset: CGSize(width: 0, height: -s * 0.006),
                blur: s * 0.014,
                color: CGColor(colorSpace: colorSpace, components: [0.05, 0.10, 0.24, 0.20])!
            )
            ctx.addPath(tilePath)
            ctx.setFillColor(CGColor(colorSpace: colorSpace, components: palette.bottom)!)
            ctx.fillPath()
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()
        let pair = [
            CGColor(colorSpace: colorSpace, components: palette.top)!,
            CGColor(colorSpace: colorSpace, components: palette.bottom)!
        ] as CFArray
        if let g = CGGradient(colorsSpace: colorSpace, colors: pair, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                g,
                start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
                end: CGPoint(x: tileRect.midX, y: tileRect.minY),
                options: []
            )
        }
        // Subtle glossy upper sheen inside each tile
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.22])!)
        ctx.fill(CGRect(x: tileRect.minX, y: tileRect.midY, width: tileRect.width, height: tileRect.height / 2))
        ctx.restoreGState()
    }

    ctx.restoreGState()

    // Crisp outer glass bezel
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.28])!)
    ctx.setLineWidth(max(1.0, s * 0.011))
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

func bigEndianUInt32(_ value: UInt32) -> Data {
    var be = value.bigEndian
    return Data(bytes: &be, count: 4)
}

var bodyData = Data()
var cachedBySize: [Int: Data] = [:]

for entry in icnsEntries {
    let pngData: Data
    if let cached = cachedBySize[entry.px] {
        pngData = cached
    } else if let rendered = renderIconPNG(size: entry.px) {
        cachedBySize[entry.px] = rendered
        pngData = rendered
    } else {
        continue
    }

    let tagData = entry.ostype.data(using: .ascii)!
    let chunkLength = UInt32(8 + pngData.count)
    bodyData.append(tagData)
    bodyData.append(bigEndianUInt32(chunkLength))
    bodyData.append(pngData)
}

var icnsData = Data()
icnsData.append("icns".data(using: .ascii)!)
icnsData.append(bigEndianUInt32(UInt32(8 + bodyData.count)))
icnsData.append(bodyData)

let outURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icnsData.write(to: outURL)
print("Generated valid Apple ICNS at \(outputPath) (\(icnsData.count) bytes)")

if let pngOutputPath, let pngData = cachedBySize[pngSize] ?? renderIconPNG(size: pngSize) {
    let pngURL = URL(fileURLWithPath: pngOutputPath)
    try FileManager.default.createDirectory(at: pngURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try pngData.write(to: pngURL)
    print("Exported \(pngSize)x\(pngSize) PNG icon at \(pngOutputPath) (\(pngData.count) bytes)")
}
