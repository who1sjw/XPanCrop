import Foundation
import AppKit
import CoreGraphics

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output_icns_path>\n", stderr)
    exit(1)
}

let outputICNSURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputICNSURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS squircle-like rounded background
    let inset = s * 0.08
    let bgRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = bgRect.width * 0.225
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Metallic dark titanium gradient
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let gradColors = [
        CGColor(red: 0.16, green: 0.17, blue: 0.19, alpha: 1.0),
        CGColor(red: 0.08, green: 0.085, blue: 0.095, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: gradColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: s * 0.5, y: bgRect.maxY), end: CGPoint(x: s * 0.5, y: bgRect.minY), options: [])
    }

    // Subtle film/sensor area inside (3:2 ghosted frame)
    let ghostW = bgRect.width * 0.72
    let ghostH = ghostW * (2.0 / 3.0)
    let ghostRect = CGRect(x: (s - ghostW) * 0.5, y: (s - ghostH) * 0.5, width: ghostW, height: ghostH)
    ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.045)
    ctx.fill(ghostRect)
    ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.12)
    ctx.setLineWidth(max(1, s * 0.004))
    ctx.stroke(ghostRect)

    // Iconic XPan 65:24 panoramic frame right in the center
    let xpanW = bgRect.width * 0.76
    let xpanH = xpanW * (24.0 / 65.0)
    let xpanRect = CGRect(x: (s - xpanW) * 0.5, y: (s - xpanH) * 0.5, width: xpanW, height: xpanH)

    // Warm horizon glow inside XPan frame
    ctx.saveGState()
    ctx.addRect(xpanRect)
    ctx.clip()
    let horizonColors = [
        CGColor(red: 0.96, green: 0.67, blue: 0.22, alpha: 0.28),
        CGColor(red: 0.18, green: 0.24, blue: 0.34, alpha: 0.45)
    ] as CFArray
    if let hGrad = CGGradient(colorsSpace: cs, colors: horizonColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            hGrad,
            start: CGPoint(x: xpanRect.midX, y: xpanRect.minY),
            end: CGPoint(x: xpanRect.midX, y: xpanRect.maxY),
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp XPan frame border
    ctx.setStrokeColor(red: 0.96, green: 0.69, blue: 0.24, alpha: 0.95)
    ctx.setLineWidth(max(1.5, s * 0.012))
    ctx.stroke(xpanRect)

    // Corner viewfinder brackets
    let bLen = xpanH * 0.30
    ctx.setStrokeColor(red: 1.0, green: 0.95, blue: 0.85, alpha: 1.0)
    ctx.setLineWidth(max(2.0, s * 0.022))
    ctx.setLineCap(.square)

    let corners: [(CGPoint, CGPoint, CGPoint)] = [
        (CGPoint(x: xpanRect.minX, y: xpanRect.minY + bLen), CGPoint(x: xpanRect.minX, y: xpanRect.minY), CGPoint(x: xpanRect.minX + bLen, y: xpanRect.minY)),
        (CGPoint(x: xpanRect.maxX - bLen, y: xpanRect.minY), CGPoint(x: xpanRect.maxX, y: xpanRect.minY), CGPoint(x: xpanRect.maxX, y: xpanRect.minY + bLen)),
        (CGPoint(x: xpanRect.minX, y: xpanRect.maxY - bLen), CGPoint(x: xpanRect.minX, y: xpanRect.maxY), CGPoint(x: xpanRect.minX + bLen, y: xpanRect.maxY)),
        (CGPoint(x: xpanRect.maxX - bLen, y: xpanRect.maxY), CGPoint(x: xpanRect.maxX, y: xpanRect.maxY), CGPoint(x: xpanRect.maxX, y: xpanRect.maxY - bLen))
    ]
    for (p1, p2, p3) in corners {
        ctx.beginPath()
        ctx.move(to: p1)
        ctx.addLine(to: p2)
        ctx.addLine(to: p3)
        ctx.strokePath()
    }

    ctx.restoreGState()

    // Outer metallic rim stroke
    ctx.addPath(bgPath)
    ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.16)
    ctx.setLineWidth(max(1, s * 0.006))
    ctx.strokePath()

    return ctx.makeImage()
}

// Standard macOS ICNS PNG chunk types
let chunks: [(String, Int)] = [
    ("icp4", 16),   // 16x16
    ("icp5", 32),   // 32x32
    ("ic11", 32),   // 16x16@2x
    ("icp6", 64),   // 64x64
    ("ic12", 64),   // 32x32@2x
    ("ic07", 128),  // 128x128
    ("ic13", 256),  // 128x128@2x
    ("ic08", 256),  // 256x256
    ("ic14", 512),  // 256x256@2x
    ("ic09", 512),  // 512x512
    ("ic10", 1024)  // 512x512@2x
]

var body = Data()
var pngCache: [Int: Data] = [:]

for (tag, px) in chunks {
    let pngData: Data
    if let cached = pngCache[px] {
        pngData = cached
    } else {
        guard let cg = renderIcon(size: px) else { continue }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let data = rep.representation(using: .png, properties: [:]) else { continue }
        pngCache[px] = data
        pngData = data
    }

    body.append(contentsOf: tag.utf8)
    var chunkLength = UInt32(8 + pngData.count).bigEndian
    body.append(Data(bytes: &chunkLength, count: 4))
    body.append(pngData)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
var totalLength = UInt32(8 + body.count).bigEndian
icns.append(Data(bytes: &totalLength, count: 4))
icns.append(body)

try icns.write(to: outputICNSURL)
