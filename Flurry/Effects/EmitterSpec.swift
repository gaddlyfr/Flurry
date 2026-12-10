import CoreGraphics
import Foundation

/// Parametry jednej warstwy cząsteczek — czysta funkcja efektu, rozmiaru ekranu i ustawień (testowalna).
struct EmitterSpec: Equatable {
    enum Particle: Equatable {
        case snowflake
        case raindrop(slant: Double)
        case fogBlob
        case leaf(color: Int)
        case glint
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
    /// Kierunek lotu na ekranie w radianach, w zwykłym układzie (oś Y w górę): 0 = w prawo, π/2 = w górę, -π/2 = w dół.
    /// `WeatherEffectView` przelicza go na `emissionLongitude` — dla emitera-linii Core Animation liczy kąt
    /// obrócony o 90° (0 = w dół). Zmierzone na ekranie 2026-12-10.
    /// Przyspieszenia (`xAcceleration`, `yAcceleration`) są w zwykłym układzie warstwy: ujemne Y = w dół.
    var longitude: CGFloat
    var emissionRange: CGFloat
    var xAcceleration: CGFloat
    var yAcceleration: CGFloat
    var spin: CGFloat
    var spinRange: CGFloat

    /// Kierunki na ekranie (patrz `longitude`).
    static let down = -CGFloat.pi / 2
    static let up = CGFloat.pi / 2
    static let right: CGFloat = 0
    static let left = CGFloat.pi

    /// Kierunek lotu na ekranie (x w prawo, y w dół).
    static func screenDirection(longitude: CGFloat) -> (right: CGFloat, down: CGFloat) {
        (cos(longitude), -sin(longitude))
    }

    /// `emissionLongitude` dla Core Animation: emiter-linia liczy kąt od kierunku „w dół” (0 = w dół, + = w prawo),
    /// emiter-prostokąt — zwykle (0 = w prawo, π/2 = w górę). Zmierzone na ekranie 2026-12-10.
    var emissionLongitude: CGFloat {
        source == .top ? longitude + .pi / 2 : longitude
    }

    /// Największy przechył śniegu i deszczu od wiatru (radiany, ok. 4°) — opady zawsze lecą w dół,
    /// wiatr tylko lekko je pochyla. Bez narastającego dryfu w bok.
    static let maxSnowTilt: CGFloat = 0.07
    static let maxRainTilt: CGFloat = 0.06

    /// Referencyjna szerokość ekranu, do której skalujemy gęstość.
    static let referenceWidth: CGFloat = 1440

    static func specs(for effect: ScreenEffect, screen: CGSize, strength: Double, slant: Double) -> [EmitterSpec] {
        let intensity = min(max(effect.intensity * strength, 0), 2)
        guard intensity > 0.01, screen.width > 0, screen.height > 0 else { return [] }
        let widthFactor = Float(screen.width / referenceWidth)
        let slant = min(max(slant, -1), 1)
        let down = Self.down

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
                    lifetime: Float(snowLifetime(height: screen.height, velocity: velocity, velocityRange: velocity * 0.45,
                                           tilt: abs(CGFloat(slant)) * maxSnowTilt, emissionRange: 0.12)),
                    scale: near ? 0.32 : 0.17, scaleRange: near ? 0.14 : 0.06,
                    alpha: near ? 0.95 : 0.6,
                    // Lekki rozrzut kąta daje naturalne kołysanie; wiatr tylko delikatnie pochyla, bez przyspieszenia w bok.
                    longitude: down + CGFloat(slant) * maxSnowTilt, emissionRange: 0.12,
                    xAcceleration: 0, yAcceleration: -4,
                    spin: 0, spinRange: 1.6
                )
            }
            return [layer(near: false), layer(near: true)]

        case .rain, .storm:
            let isStorm: Bool = { if case .storm = effect { return true }; return false }()
            // Krople startują wolniej i przyspieszają w dół (grawitacja) — naturalniej i zawsze przelatują cały ekran.
            let velocity: CGFloat = isStorm ? 420 : 320
            let velocityRange = velocity * 0.25
            let gravity: CGFloat = isStorm ? 2600 : 2200
            let angle = CGFloat(slant) * maxRainTilt
            let rate = Float(isStorm ? 1100 : 800) * Float(intensity) * widthFactor
            let lifetime = fallTime(distance: screen.height + 160, velocity: velocity - velocityRange, gravity: gravity) * 1.25
            return [EmitterSpec(
                particle: .raindrop(slant: Double(angle)), source: .top,
                birthRate: rate,
                velocity: velocity, velocityRange: velocityRange,
                lifetime: Float(lifetime),
                scale: 0.6, scaleRange: 0.2,
                alpha: isStorm ? 0.7 : 0.6,
                longitude: down + angle, emissionRange: 0.02,
                // Przyspieszenie w kierunku lotu (z przechyłem wiatru).
                xAcceleration: sin(angle) * gravity, yAcceleration: -cos(angle) * gravity,
                spin: 0, spinRange: 0
            )]

        case .leaves:
            // Trzy kolory liści; opadają powoli, wirują i dryfują z wiatrem.
            let velocity: CGFloat = 70
            let velocityRange: CGFloat = 30
            let gravity: CGFloat = 18
            let lifetime = fallTime(distance: screen.height + 120, velocity: velocity - velocityRange, gravity: gravity) * 1.3
            return (0..<3).map { color in
                EmitterSpec(
                    particle: .leaf(color: color), source: .top,
                    birthRate: Float(4.5 * intensity) * widthFactor,
                    velocity: velocity, velocityRange: velocityRange,
                    lifetime: Float(lifetime),
                    scale: 0.42, scaleRange: 0.14,
                    alpha: 0.95,
                    longitude: down + CGFloat(slant) * 0.6, emissionRange: 0.5,
                    xAcceleration: CGFloat(slant) * 35, yAcceleration: -gravity,
                    spin: 0, spinRange: 3.2
                )
            }

        case .sunshine:
            // Kilka ciepłych, miękkich refleksów powoli unoszących się w górnej części ekranu.
            return [EmitterSpec(
                particle: .glint, source: .area,
                birthRate: Float(0.5 * intensity) * widthFactor,
                velocity: 10, velocityRange: 6,
                lifetime: 16,
                scale: 1.4, scaleRange: 0.8,
                alpha: Float(0.10 * intensity),
                longitude: Self.up, emissionRange: 1.2,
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
                longitude: slant >= 0 ? Self.right : Self.left, emissionRange: 0.3,
                xAcceleration: 0, yAcceleration: 0,
                spin: 0, spinRange: 0.05
            )]
        }
    }

    /// Czas życia płatka: najwolniejszy płatek lecący najbardziej ukośnie (wiatr + rozrzut kąta) i żyjący najkrócej
    /// (−15%) musi przelecieć cały ekran z zapasem.
    static func snowLifetime(height: CGFloat, velocity: CGFloat, velocityRange: CGFloat, tilt: CGFloat, emissionRange: CGFloat) -> CGFloat {
        let slowestDown = max((velocity - velocityRange) * cos(min(tilt + emissionRange, 1.2)), 8)
        return (height + 160) / slowestDown / 0.85
    }

    /// Czy zmianę efektu da się zrobić płynnie na istniejących warstwach (ten sam rodzaj i liczba warstw).
    static func canUpdateInPlace(from old: [EmitterSpec], to new: [EmitterSpec]) -> Bool {
        !old.isEmpty && old.count == new.count
            && zip(old, new).allSatisfy { sameKind($0.particle, $1.particle) && $0.source == $1.source }
    }

    private static func sameKind(_ a: Particle, _ b: Particle) -> Bool {
        switch (a, b) {
        case (.snowflake, .snowflake), (.fogBlob, .fogBlob), (.glint, .glint): true
        case let (.leaf(x), .leaf(y)): x == y
        // Obrazek kropli zależy od przechyłu — inny przechył wymaga nowej warstwy.
        case let (.raindrop(x), .raindrop(y)): x == y
        default: false
        }
    }

    /// Czas spadku na zadaną odległość przy prędkości początkowej i przyspieszeniu: d = v·t + ½·g·t².
    static func fallTime(distance: CGFloat, velocity: CGFloat, gravity: CGFloat) -> CGFloat {
        guard gravity > 0 else { return distance / max(velocity, 1) }
        return (-velocity + (velocity * velocity + 2 * gravity * distance).squareRoot()) / gravity
    }

    /// Najkrótsza droga cząsteczki w dół (najwolniejsza i najkrócej żyjąca) — do sprawdzenia, czy przeleci ekran.
    var minimumFallDistance: CGFloat {
        let time = CGFloat(lifetime) * 0.85 // lifetimeRange = 15%
        let speed = velocity - velocityRange
        // Najbardziej ukośny kierunek w stożku emisji (najmniejsza składowa w dół).
        let worst = [longitude - emissionRange, longitude + emissionRange]
            .map { Self.screenDirection(longitude: $0).down }.min() ?? 0
        return speed * time * worst - 0.5 * yAcceleration * time * time
    }

    /// Czy przy burzy pokazywać błyski.
    static func hasLightning(_ effect: ScreenEffect) -> Bool {
        if case .storm = effect { return true }
        return false
    }
}
