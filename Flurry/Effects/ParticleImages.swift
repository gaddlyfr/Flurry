import AppKit

/// Obrazki cząsteczek generowane w kodzie (bez zasobów graficznych).
enum ParticleImages {
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)

    private static func context(width: Int, height: Int) -> CGContext? {
        guard let colorSpace else { return nil }
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                         space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Miękki płatek śniegu z delikatną ciemniejszą obwódką — widoczny także na jasnych oknach.
    static let snowflake: CGImage? = {
        let size = 32
        guard let ctx = context(width: size, height: size), let space = colorSpace else { return nil }
        let center = CGPoint(x: size / 2, y: size / 2)
        let radius = CGFloat(size) / 2
        // Cień/obwódka pod płatkiem.
        let shadow = [CGColor(red: 0.25, green: 0.25, blue: 0.4, alpha: 0.35), CGColor(red: 0.25, green: 0.25, blue: 0.4, alpha: 0)] as CFArray
        if let gradient = CGGradient(colorsSpace: space, colors: shadow, locations: [0.35, 1]) {
            ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        }
        let colors = [CGColor(red: 1, green: 1, blue: 1, alpha: 1), CGColor(red: 1, green: 1, blue: 1, alpha: 0.7),
                      CGColor(red: 0.95, green: 0.95, blue: 1, alpha: 0)] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.3, 0.62]) else { return nil }
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        return ctx.makeImage()
    }()

    /// Kropla deszczu: cienka smuga z gradientem, obrócona o kąt opadu (komórka emitera nie obraca się sama).
    static func raindrop(slant: Double) -> CGImage? {
        let length: CGFloat = 52
        let width: CGFloat = 2.4
        let angle = CGFloat(slant)
        let boxWidth = Int(ceil(abs(sin(angle)) * length + width * 2 + 4))
        let boxHeight = Int(ceil(abs(cos(angle)) * length + 4))
        guard let ctx = context(width: boxWidth, height: boxHeight), let space = colorSpace else { return nil }
        ctx.translateBy(x: CGFloat(boxWidth) / 2, y: CGFloat(boxHeight) / 2)
        // Ten sam kąt co kierunek lotu (emissionLongitude = -π/2 + kąt), więc smuga leży wzdłuż toru kropli.
        ctx.rotate(by: angle)
        let rect = CGRect(x: -width / 2, y: -length / 2, width: width, height: length)
        let path = CGPath(roundedRect: rect, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil)
        // Ciemniejszy kontur — kropla widoczna na jasnych oknach.
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(red: 0.2, green: 0.25, blue: 0.4, alpha: 0.35))
        ctx.setLineWidth(1.2)
        ctx.strokePath()
        ctx.addPath(path)
        ctx.clip()
        let colors = [CGColor(red: 0.85, green: 0.9, blue: 1, alpha: 0), CGColor(red: 0.9, green: 0.94, blue: 1, alpha: 0.9)] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { return nil }
        // W układzie CG oś Y w górę: jasny „łeb” kropli na dole (kierunek spadania).
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: length / 2), end: CGPoint(x: 0, y: -length / 2), options: [])
        return ctx.makeImage()
    }

    /// Duża, bardzo miękka plama mgły.
    static let fogBlob: CGImage? = {
        let size = 256
        guard let ctx = context(width: size, height: size), let space = colorSpace else { return nil }
        let center = CGPoint(x: size / 2, y: size / 2)
        let colors = [CGColor(red: 0.95, green: 0.95, blue: 1, alpha: 1), CGColor(red: 0.95, green: 0.95, blue: 1, alpha: 0)] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { return nil }
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(size) / 2, options: [])
        return ctx.makeImage()
    }()

    /// Jesienne kolory liści: pomarańczowy, czerwony, złoty.
    static let leafColors: [(CGFloat, CGFloat, CGFloat)] = [(0.95, 0.55, 0.15), (0.80, 0.22, 0.12), (0.95, 0.78, 0.25)]

    /// Liść: wydłużony kształt z ogonkiem i nerwem.
    static func leaf(color index: Int) -> CGImage? {
        let width = 40, height = 52
        guard let ctx = context(width: width, height: height) else { return nil }
        let (r, g, b) = leafColors[index % leafColors.count]
        let w = CGFloat(width), h = CGFloat(height)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: w / 2, y: h - 4))
        path.addCurve(to: CGPoint(x: w / 2, y: 10), control1: CGPoint(x: w - 2, y: h * 0.7), control2: CGPoint(x: w - 4, y: h * 0.25))
        path.addCurve(to: CGPoint(x: w / 2, y: h - 4), control1: CGPoint(x: 4, y: h * 0.25), control2: CGPoint(x: 2, y: h * 0.7))
        ctx.addPath(path)
        ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
        ctx.fillPath()
        // Ciemniejszy kontur — liść widoczny też na jasnych oknach.
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(red: r * 0.55, green: g * 0.45, blue: b * 0.4, alpha: 0.8))
        ctx.setLineWidth(1.2)
        ctx.strokePath()
        // Nerw i ogonek.
        ctx.setStrokeColor(CGColor(red: r * 0.6, green: g * 0.5, blue: b * 0.4, alpha: 0.9))
        ctx.setLineWidth(1.4)
        ctx.move(to: CGPoint(x: w / 2, y: h - 6))
        ctx.addLine(to: CGPoint(x: w / 2, y: 2))
        ctx.strokePath()
        return ctx.makeImage()
    }

    /// Ciepły, miękki refleks światła.
    static let glint: CGImage? = {
        let size = 128
        guard let ctx = context(width: size, height: size), let space = colorSpace else { return nil }
        let center = CGPoint(x: size / 2, y: size / 2)
        let colors = [CGColor(red: 1, green: 0.93, blue: 0.75, alpha: 1), CGColor(red: 1, green: 0.85, blue: 0.6, alpha: 0)] as CFArray
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { return nil }
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(size) / 2, options: [])
        return ctx.makeImage()
    }()

    static func image(for particle: EmitterSpec.Particle) -> CGImage? {
        switch particle {
        case .snowflake: snowflake
        case let .raindrop(slant): raindrop(slant: slant)
        case .fogBlob: fogBlob
        case let .leaf(color): leaf(color: color)
        case .glint: glint
        }
    }
}
