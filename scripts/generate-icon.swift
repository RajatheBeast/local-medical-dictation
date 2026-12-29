#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-iconset-dir>\n", stderr)
    exit(1)
}

let iconsetDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func renderIcon(pixels: Int) -> Data? {
    let size = CGFloat(pixels)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.setAllowsAntialiasing(true)
    cg.setShouldAntialias(true)

    // macOS HIG icon canvas proportions (~82% inset squircle)
    let margin = size * 0.09
    let rect = CGRect(x: margin, y: margin, width: size - margin * 2, height: size - margin * 2)
    let cornerRadius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.035,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28)
    )
    cg.setFillColor(CGColor(red: 0.06, green: 0.45, blue: 0.58, alpha: 1.0))
    cg.addPath(path)
    cg.fillPath()
    cg.restoreGState()

    // Clip to rounded icon tile and draw clean clinical teal-blue gradient
    cg.saveGState()
    cg.addPath(path)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.07, green: 0.62, blue: 0.68, alpha: 1.0), // clean clinical teal top
        CGColor(red: 0.08, green: 0.36, blue: 0.66, alpha: 1.0)  // calm medical navy-blue bottom
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: size * 0.2, y: size),
            end: CGPoint(x: size * 0.8, y: 0),
            options: []
        )
    }

    // Subtle inner top highlight for native macOS polish
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    cg.setLineWidth(max(1.0, size * 0.008))
    cg.addPath(path)
    cg.strokePath()
    cg.restoreGState()

    // Draw crisp minimalist SF Symbol stethoscope centered in the tile
    let symbolConfig = NSImage.SymbolConfiguration(pointSize: size * 0.46, weight: .medium)
        .applying(.init(paletteColors: [.white]))

    if let symbol = NSImage(systemSymbolName: "stethoscope", accessibilityDescription: nil)?
        .withSymbolConfiguration(symbolConfig)
    {
        let symSize = symbol.size
        let targetMax = rect.width * 0.62
        let scale = min(targetMax / max(symSize.width, 1), targetMax / max(symSize.height, 1))
        let drawW = symSize.width * scale
        let drawH = symSize.height * scale
        let drawRect = NSRect(
            x: (size - drawW) / 2.0,
            y: (size - drawH) / 2.0,
            width: drawW,
            height: drawH
        )

        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -size * 0.012),
            blur: size * 0.025,
            color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.22)
        )
        symbol.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        cg.restoreGState()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    guard let data = renderIcon(pixels: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    let outURL = iconsetDir.appendingPathComponent(filename)
    try data.write(to: outURL)
}

print("Generated iconset at \(iconsetDir.path)")
