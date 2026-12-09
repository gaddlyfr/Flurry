#!/usr/bin/env swift
// Generuje ikonę aplikacji Za Oknem (czarne tło, fioletowy płatek śniegu z kroplami i iskrami).
// Użycie: swift scripts/generate_icon.swift ZaOknem/Resources/Assets.xcassets/AppIcon.appiconset
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let violetLight = color(0xB79CFF)
let violetDeep = color(0x6A3CF0)
let accent = CGGradient(colorsSpace: colorSpace, colors: [violetLight, violetDeep] as CFArray, locations: [0, 1])!

/// Czteroramienna iskra.
func sparklePath(center: CGPoint, radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let inner = radius * 0.18
    let points = [
        CGPoint(x: center.x, y: center.y + radius),
        CGPoint(x: center.x + radius, y: center.y),
        CGPoint(x: center.x, y: center.y - radius),
        CGPoint(x: center.x - radius, y: center.y),
    ]
    path.move(to: points[0])
    for index in 1...4 {
        let point = points[index % 4]
        path.addQuadCurve(to: point, control: CGPoint(
            x: center.x + (index % 2 == 1 ? inner : -inner) * (index <= 2 ? 1 : -1),
            y: center.y + (index <= 2 ? inner : -inner) * (index % 2 == 1 ? 1 : -1)
        ))
    }
    path.closeSubpath()
    return path
}

func drawIcon(size: Int) -> CGImage? {
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)
    context.setShouldAntialias(true)
    context.interpolationQuality = .high

    // Kształt ikony wg siatki macOS: 824×824 z marginesem 100 pt.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Cień pod ikoną.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x000000, 0.5))
    context.addPath(tilePath)
    context.setFillColor(color(0x000000))
    context.fillPath()
    context.restoreGState()

    // Tło: czerń z delikatnym gradientem.
    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    let background = CGGradient(colorsSpace: colorSpace, colors: [color(0x0E0B14), color(0x000000)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    // Poświata akcentu.
    let glow = CGGradient(colorsSpace: colorSpace, colors: [color(0x7C3CFF, 0.5), color(0x4B1FA8, 0.0)] as CFArray, locations: [0, 1])!
    context.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 512), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 430, options: [])
    context.restoreGState()

    // Obramowanie 1 px (w skali ikony).
    context.addPath(CGPath(roundedRect: tile.insetBy(dx: 2, dy: 2), cornerWidth: 183, cornerHeight: 183, transform: nil))
    context.setStrokeColor(color(0x2A1F45))
    context.setLineWidth(4)
    context.strokePath()

    // Płatek śniegu: 6 ramion z odgałęzieniami, gradient fioletu i poświata.
    let center = CGPoint(x: 512, y: 540)
    let flake = CGMutablePath()
    for arm in 0..<6 {
        let angle = CGFloat(arm) * .pi / 3 + .pi / 2
        func point(_ distance: CGFloat, _ offset: CGFloat = 0) -> CGPoint {
            CGPoint(x: center.x + cos(angle + offset) * distance, y: center.y + sin(angle + offset) * distance)
        }
        flake.move(to: center)
        flake.addLine(to: point(250))
        // Dwie pary odgałęzień.
        for (base, length) in [(CGFloat(110), CGFloat(80)), (CGFloat(180), CGFloat(60))] {
            let origin = point(base)
            for side in [CGFloat(-1), 1] {
                let branchAngle = angle + side * .pi / 4
                flake.move(to: origin)
                flake.addLine(to: CGPoint(x: origin.x + cos(branchAngle) * length, y: origin.y + sin(branchAngle) * length))
            }
        }
    }
    let flakeStroke = flake.copy(strokingWithWidth: 34, lineCap: .round, lineJoin: .round, miterLimit: 10)

    context.saveGState()
    context.setShadow(offset: .zero, blur: 70, color: color(0x8B5CF6, 0.95))
    context.addPath(flakeStroke)
    context.setFillColor(color(0x6A3CF0))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(flakeStroke)
    context.clip()
    context.drawLinearGradient(accent, start: CGPoint(x: 300, y: 790), end: CGPoint(x: 724, y: 290), options: [])
    context.restoreGState()

    // Środek płatka.
    context.addEllipse(in: CGRect(x: center.x - 42, y: center.y - 42, width: 84, height: 84))
    context.setFillColor(color(0xE9E0FF))
    context.fillPath()

    // Krople deszczu u dołu.
    for (x, y) in [(CGFloat(330), CGFloat(230)), (CGFloat(512), CGFloat(190)), (CGFloat(694), CGFloat(230))] {
        let drop = CGMutablePath()
        drop.move(to: CGPoint(x: x, y: y + 52))
        drop.addCurve(to: CGPoint(x: x, y: y - 22), control1: CGPoint(x: x + 30, y: y + 10), control2: CGPoint(x: x + 30, y: y - 22))
        drop.addCurve(to: CGPoint(x: x, y: y + 52), control1: CGPoint(x: x - 30, y: y - 22), control2: CGPoint(x: x - 30, y: y + 10))
        context.saveGState()
        context.setShadow(offset: .zero, blur: 20, color: color(0x8B5CF6, 0.9))
        context.addPath(drop)
        context.setFillColor(color(0xB79CFF, 0.9))
        context.fillPath()
        context.restoreGState()
    }

    // Iskry.
    func sparkle(_ center: CGPoint, _ radius: CGFloat, _ alpha: CGFloat) {
        context.saveGState()
        context.setShadow(offset: .zero, blur: radius * 0.7, color: color(0xA98BFF, 0.95))
        context.addPath(sparklePath(center: center, radius: radius))
        context.setFillColor(color(0xF6F0FF, alpha))
        context.fillPath()
        context.restoreGState()
    }
    sparkle(CGPoint(x: 790, y: 800), 50, 1)
    sparkle(CGPoint(x: 245, y: 790), 28, 0.85)

    return context.makeImage()
}

let entries: [(points: Int, scale: Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
var images: [[String: String]] = []

for entry in entries {
    let pixels = entry.points * entry.scale
    let name = "icon_\(entry.points)x\(entry.points)\(entry.scale == 2 ? "@2x" : "").png"
    let url = outputDirectory.appending(path: name)
    guard let image = drawIcon(size: pixels),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Nie udało się wygenerować \(name)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("Zapis \(name) nie powiódł się") }
    images.append(["idiom": "mac", "scale": "\(entry.scale)x", "size": "\(entry.points)x\(entry.points)", "filename": name])
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: outputDirectory.appending(path: "Contents.json"))
print("Wygenerowano \(images.count) plików ikony w \(outputDirectory.path)")
