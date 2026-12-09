import CoreGraphics
import Foundation

/// Parametry jednej warstwy cząsteczek — czysta funkcja efektu, rozmiaru ekranu i ustawień (testowalna).
struct EmitterSpec: Equatable {
    enum Particle: Equatable {
        case snowflake
        case raindrop(slant: Double)
        case fogBlob
    }

    enum Source: Equatable {
        /// Linia nad górną krawędzią ekranu (opady).
        case top
        /// Cały ekran (mgła).
        case area
    }

    var particle: Particle
    var source: Source
    /// Cząsteczek na sekundę.
    var birthRate: Float
    /// pt/s
    var velocity: CGFloat
    var velocityRange: CGFloat
    var lifetime: Float
    var scale: CGFloat
    var scaleRange: CGFloat
    var alpha: Float
    /// Kierunek lotu w radianach (układ Core Animation: oś Y w górę, -π/2 = w dół).
    var longitude: CGFloat
    var emissionRange: CGFloat
    var xAcceleration: CGFloat
    var yAcceleration: CGFloat
    var spin: CGFloat
    var spinRange: CGFloat

    /// Referencyjna szerokość ekranu, do której skalujemy gęstość.
    static let referenceWidth: CGFloat = 1440

    static func specs(for effect: ScreenEffect, screen: CGSize, strength: Double, slant: Double) -> [EmitterSpec] {
        let intensity = min(max(effect.intensity * strength, 0), 2)
        guard intensity > 0.01, screen.width > 0, screen.height > 0 else { return [] }
        let widthFactor = Float(screen.width / referenceWidth)
        let slant = min(max(slant, -1), 1)
        let down = -CGFloat.pi / 2

        switch effect {
        case .none:
            return []

        case .snow:
            // Dwie warstwy: bliska (większe, szybsze płatki) i daleka (drobniejsze, wolniejsze) — głębia.
            func layer(near: Bool) -> EmitterSpec {
                let velocity: CGFloat = near ? 85 : 42
                let rate = Float(near ? 70 : 110) * Float(intensity) * widthFactor
                return EmitterSpec(
                    particle: .snowflake, source: .top,
                    birthRate: rate,
                    velocity: velocity, velocityRange: velocity * 0.45,
                    lifetime: Float((screen.height + 120) / (velocity * 0.55)),
                    scale: near ? 0.55 : 0.28, scaleRange: near ? 0.3 : 0.12,
                    alpha: near ? 0.95 : 0.6,
                    longitude: down + CGFloat(slant) * 0.55, emissionRange: 0.25,
                    xAcceleration: CGFloat(slant) * (near ? 28 : 14), yAcceleration: -4,
                    spin: 0, spinRange: 1.6
                )
            }
            return [layer(near: false), layer(near: true)]

        case .rain, .storm:
            let isStorm: Bool = { if case .storm = effect { return true }; return false }()
            let velocity: CGFloat = isStorm ? 1150 : 900
            let angle = CGFloat(slant) * (isStorm ? 0.45 : 0.32)
            let rate = Float(isStorm ? 1100 : 800) * Float(intensity) * widthFactor
            return [EmitterSpec(
                particle: .raindrop(slant: Double(angle)), source: .top,
                birthRate: rate,
                velocity: velocity, velocityRange: velocity * 0.2,
                lifetime: Float((screen.height + 200) / (velocity * 0.8)),
                scale: 0.6, scaleRange: 0.25,
                alpha: isStorm ? 0.7 : 0.6,
                longitude: down + angle, emissionRange: 0.02,
                xAcceleration: 0, yAcceleration: 0,
                spin: 0, spinRange: 0
            )]

        case .fog:
            return [EmitterSpec(
                particle: .fogBlob, source: .area,
                birthRate: Float(0.9 * intensity) * widthFactor,
                velocity: 14, velocityRange: 8,
                lifetime: 26,
                scale: 3.2, scaleRange: 1.2,
                alpha: Float(0.08 + 0.08 * intensity),
                longitude: slant >= 0 ? 0 : .pi, emissionRange: 0.3,
                xAcceleration: 0, yAcceleration: 0,
                spin: 0, spinRange: 0.05
            )]
        }
    }

    /// Czy przy burzy pokazywać błyski.
    static func hasLightning(_ effect: ScreenEffect) -> Bool {
        if case .storm = effect { return true }
        return false
    }
}
