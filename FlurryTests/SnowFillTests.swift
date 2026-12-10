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
