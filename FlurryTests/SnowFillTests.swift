import QuartzCore
import XCTest
@testable import Flurry

final class SnowFillTests: XCTestCase {
    func testSnowCrossesWholeScreenInAnyWind() {
        for size in [CGSize(width: 1440, height: 900), CGSize(width: 2560, height: 1600), CGSize(width: 1920, height: 1080)] {
            for slant in [-1.0, -0.5, 0, 0.5, 1] {
                for spec in EmitterSpec.specs(for: .snow(intensity: 1), screen: size, strength: 1, slant: slant) {
                    XCTAssertGreaterThanOrEqual(spec.minimumFallDistance, size.height + 40,
                                                "Najwolniejszy płatek musi dolecieć do dołu (wiatr \(slant), ekran \(size))")
                }
            }
        }
    }

    func testUpdateInPlaceOnlyForSameKind() {
        let size = CGSize(width: 1440, height: 900)
        let weak = EmitterSpec.specs(for: .snow(intensity: 0.3), screen: size, strength: 1, slant: 0)
        let strongWindy = EmitterSpec.specs(for: .snow(intensity: 1), screen: size, strength: 1, slant: 0.8)
        let rain = EmitterSpec.specs(for: .rain(intensity: 1), screen: size, strength: 1, slant: 0)
        XCTAssertTrue(EmitterSpec.canUpdateInPlace(from: weak, to: strongWindy))
        XCTAssertFalse(EmitterSpec.canUpdateInPlace(from: weak, to: rain))
        XCTAssertFalse(EmitterSpec.canUpdateInPlace(from: [], to: weak))
    }

    @MainActor
    func testEmittersStartPrefilledAndStrengthChangeDoesNotRestart() {
        let view = WeatherEffectView(frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        view.apply(effect: .snow(intensity: 0.5), strength: 1, slant: 0)
        XCTAssertEqual(view.emitters.count, 2)
        let now = CACurrentMediaTime()
        for (emitter, spec) in zip(view.emitters, view.builtSpecs) {
            XCTAssertLessThanOrEqual(emitter.beginTime, now - CFTimeInterval(spec.lifetime) + 1,
                                     "Warstwa startuje „z przeszłości” — ekran od razu pełny")
        }
        let first = view.emitters.map(ObjectIdentifier.init)
        view.apply(effect: .snow(intensity: 0.9), strength: 1, slant: 0.6)
        XCTAssertEqual(view.emitters.map(ObjectIdentifier.init), first, "Silniejszy śnieg/wiatr — te same warstwy, bez restartu")
        let rate = view.emitters[0].value(forKeyPath: "emitterCells.particle.birthRate") as? Float
        XCTAssertEqual(rate, view.builtSpecs[0].birthRate)
        view.apply(effect: .rain(intensity: 1), strength: 1, slant: 0)
        XCTAssertNotEqual(view.emitters.map(ObjectIdentifier.init), first, "Inny rodzaj opadów — nowe warstwy")
    }
}

/// Kierunki lotu (zwykły układ) i przeliczenie na kąt Core Animation — zmierzone na ekranie 2026-12-10.
final class EmissionDirectionTests: XCTestCase {
    func testFallingEffectsStartDownward() {
        let size = CGSize(width: 1440, height: 900)
        let effects: [ScreenEffect] = [.snow(intensity: 1), .rain(intensity: 1), .storm(intensity: 1), .leaves(intensity: 1)]
        for effect in effects {
            for slant in [-1.0, 0, 1] {
                for spec in EmitterSpec.specs(for: effect, screen: size, strength: 1, slant: slant) {
                    let direction = EmitterSpec.screenDirection(longitude: spec.longitude)
                    XCTAssertGreaterThan(direction.down, 0.5, "\(effect) startuje w dół (wiatr \(slant))")
                    if slant > 0 { XCTAssertGreaterThan(direction.right, 0, "Wiatr z zachodu przechyla w prawo") }
                    if slant < 0 { XCTAssertLessThan(direction.right, 0) }
                }
            }
        }
    }

    func testFogDriftsWithWind() {
        let size = CGSize(width: 1440, height: 900)
        let east = EmitterSpec.specs(for: .fog(intensity: 1), screen: size, strength: 1, slant: 0.5)[0]
        let west = EmitterSpec.specs(for: .fog(intensity: 1), screen: size, strength: 1, slant: -0.5)[0]
        XCTAssertGreaterThan(EmitterSpec.screenDirection(longitude: east.longitude).right, 0.9)
        XCTAssertLessThan(EmitterSpec.screenDirection(longitude: west.longitude).right, -0.9)
    }

    /// Pomiary: emiter-linia z kątem CA 0 → płatki w dół (równo na całym ekranie), +0,4 → w dół i w prawo
    /// (bok/dół = tan 0,4); emiter-prostokąt z kątem 0 → w prawo, π/2 → w górę.
    func testCoreAnimationAngleMatchesMeasurements() {
        let size = CGSize(width: 1440, height: 900)
        for spec in EmitterSpec.specs(for: .snow(intensity: 1), screen: size, strength: 1, slant: 0) {
            XCTAssertEqual(spec.emissionLongitude, 0, accuracy: 0.0001, "Linia: 0 = w dół")
        }
        for spec in EmitterSpec.specs(for: .rain(intensity: 1), screen: size, strength: 1, slant: 1) {
            XCTAssertGreaterThan(spec.emissionLongitude, 0, "Linia: dodatni kąt = w prawo")
        }
        let fog = EmitterSpec.specs(for: .fog(intensity: 1), screen: size, strength: 1, slant: 0.5)[0]
        XCTAssertEqual(fog.emissionLongitude, 0, accuracy: 0.0001, "Prostokąt: 0 = w prawo")
        let glint = EmitterSpec.specs(for: .sunshine(intensity: 1), screen: size, strength: 1, slant: 0)[0]
        XCTAssertEqual(glint.emissionLongitude, .pi / 2, accuracy: 0.0001, "Prostokąt: π/2 = w górę")
    }

    func testGlintsRise() {
        let spec = EmitterSpec.specs(for: .sunshine(intensity: 1), screen: CGSize(width: 1440, height: 900), strength: 1, slant: 0)[0]
        XCTAssertLessThan(EmitterSpec.screenDirection(longitude: spec.longitude).down, 0)
    }
}

final class StraightFallTests: XCTestCase {
    /// Śnieg i deszcz zawsze lecą w dół — nawet przy najsilniejszym wietrze przesunięcie w bok na całej wysokości
    /// ekranu to najwyżej kilka procent (lekki przechył, bez narastającego dryfu).
    func testSnowAndRainFallStraightDownInStrongWind() {
        let size = CGSize(width: 1440, height: 900)
        for effect: ScreenEffect in [.snow(intensity: 1), .rain(intensity: 1), .storm(intensity: 1)] {
            for slant in [-1.0, 1.0] {
                for spec in EmitterSpec.specs(for: effect, screen: size, strength: 1, slant: slant) {
                    let tilt = abs(spec.longitude - EmitterSpec.down)
                    XCTAssertLessThanOrEqual(tilt, 0.08, "\(effect): przechył najwyżej ~4°")
                    XCTAssertLessThanOrEqual(tan(tilt) * size.height, size.height * 0.08, "\(effect): w bok najwyżej 8% wysokości")
                    if case .snowflake = spec.particle {
                        XCTAssertEqual(spec.xAcceleration, 0, "Śnieg bez przyspieszenia w bok")
                    }
                }
            }
        }
    }
}
