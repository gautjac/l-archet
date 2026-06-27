#!/usr/bin/env swift

// Generates L'Archet's app icon: a dark walnut luthier-bench squircle holding a violin
// bow drawn diagonally. The stick is warm varnished wood; the hair is a single taut line
// of resonant amber — a string catching light — with soft sound-ripples lifting off it.
// "An instrument you play by drawing."
//
// Run from the project root: `swift scripts/make-icon.swift`
// Writes icon-1024.png into LArchet/Resources/Assets.xcassets/AppIcon.appiconset.

import AppKit
import CoreGraphics
import Foundation

let groundTop = CGColor(srgbRed: 0.110, green: 0.084, blue: 0.066, alpha: 1) // walnut, lit
let groundBot = CGColor(srgbRed: 0.043, green: 0.033, blue: 0.027, alpha: 1) // bench shadow
let woodLo    = CGColor(srgbRed: 0.46, green: 0.33, blue: 0.20, alpha: 1)    // maple shadow
let woodHi    = CGColor(srgbRed: 0.85, green: 0.71, blue: 0.49, alpha: 1)    // varnished spruce
let amber     = CGColor(srgbRed: 0.93, green: 0.62, blue: 0.24, alpha: 1)
let amberHi   = CGColor(srgbRed: 1.0,  green: 0.82, blue: 0.46, alpha: 1)

func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: pixelSize, height: pixelSize,
        bitsPerComponent: 8, bytesPerRow: 0, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("CGContext init failed") }
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Background squircle, lit from upper-left.
    let corner = size * 0.2237
    let bg = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    ctx.saveGState()
    ctx.addPath(bg); ctx.clip()
    ctx.setFillColor(groundBot); ctx.fill(rect)
    if let g = CGGradient(colorsSpace: cs, colors: [groundTop, groundBot] as CFArray, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: size * 0.32, y: size * 0.72),
                               startRadius: 0,
                               endCenter: CGPoint(x: size * 0.5, y: size * 0.5),
                               endRadius: size * 0.95, options: [.drawsAfterEndLocation])
    }

    // Geometry of the bow: from lower-left frog to upper-right tip.
    let frog = CGPoint(x: size * 0.20, y: size * 0.24)
    let tip  = CGPoint(x: size * 0.80, y: size * 0.78)
    // A slight bow-curve control point (the stick bends away from the hair).
    let stickCtrl = CGPoint(x: size * 0.36, y: size * 0.58)

    // --- Sound ripples lifting off the hair (behind the bow) ---
    ctx.saveGState()
    let mid = CGPoint(x: (frog.x + tip.x) / 2, y: (frog.y + tip.y) / 2)
    for (i, rr) in [0.30, 0.42, 0.55].enumerated() {
        let alpha = 0.5 - Double(i) * 0.14
        ctx.setStrokeColor(amber.copy(alpha: CGFloat(alpha))!)
        ctx.setLineWidth(size * (0.012 - CGFloat(i) * 0.0028))
        let r = size * CGFloat(rr)
        // Arc fragments perpendicular to the bow, suggesting resonance.
        ctx.addArc(center: mid, radius: r,
                   startAngle: .pi * 0.62, endAngle: .pi * 1.05, clockwise: false)
        ctx.strokePath()
    }
    ctx.restoreGState()

    // --- The stick (wood), slightly curved, with a soft varnish gradient ---
    ctx.saveGState()
    let stick = CGMutablePath()
    stick.move(to: frog)
    stick.addQuadCurve(to: tip, control: stickCtrl)
    ctx.addPath(stick)
    ctx.setLineCap(.round)
    ctx.setLineWidth(size * 0.052)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    if let g = CGGradient(colorsSpace: cs, colors: [woodLo, woodHi] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(g, start: frog, end: tip, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()

    // Frog (the heel of the bow) — a small darker block at the lower end.
    ctx.saveGState()
    ctx.setFillColor(CGColor(srgbRed: 0.18, green: 0.12, blue: 0.09, alpha: 1))
    let frogR = size * 0.045
    let frogRect = CGRect(x: frog.x - frogR, y: frog.y - frogR * 0.8, width: frogR * 2.2, height: frogR * 1.6)
    let frogPath = CGPath(roundedRect: frogRect, cornerWidth: frogR * 0.4, cornerHeight: frogR * 0.4, transform: nil)
    ctx.addPath(frogPath); ctx.fillPath()
    ctx.restoreGState()

    // --- The hair: a single taut, glowing amber line (the resonant string) ---
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.05, color: amber.copy(alpha: 0.9)!)
    ctx.setStrokeColor(amberHi)
    ctx.setLineCap(.round)
    ctx.setLineWidth(size * 0.018)
    ctx.move(to: frog)
    ctx.addLine(to: tip)
    ctx.strokePath()
    ctx.restoreGState()

    // Tip ember — bright bloom where the bow is "playing".
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.06, color: amberHi.copy(alpha: 0.9)!)
    ctx.setFillColor(amberHi)
    let emberR = size * 0.032
    ctx.fillEllipse(in: CGRect(x: tip.x - emberR, y: tip.y - emberR, width: emberR * 2, height: emberR * 2))
    ctx.restoreGState()

    ctx.restoreGState() // un-clip bg

    guard let cg = ctx.makeImage() else { fatalError("makeImage failed") }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("PNG encode failed") }
    return png
}

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let projectRoot = scriptURL.deletingLastPathComponent()
let outDir = projectRoot
    .appendingPathComponent("LArchet/Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
let outURL = outDir.appendingPathComponent("icon-1024.png")
let data = renderIcon(pixelSize: 1024)
try data.write(to: outURL)
print("Wrote \(outURL.path) (\(data.count) bytes)")
