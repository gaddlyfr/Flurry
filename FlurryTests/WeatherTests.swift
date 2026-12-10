import XCTest
@testable import Flurry

final class WeatherParsingTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "json")))
    }

    func testParsesRealGeocodingResponse() throws {
        let cities = try OpenMeteoClient.parseCities(fixture("geocoding"))
        XCTAssertEqual(cities.first?.name, "Warszawa")
        XCTAssertEqual(cities.first?.subtitle, "Województwo mazowieckie, Polska")
        XCTAssertEqual(cities.first?.latitude ?? 0, 52.23, accuracy: 0.01)
        XCTAssertEqual(Set(cities.map(\.id)).count, cities.count, "Różne miasta o tej samej nazwie mają różne Id")
    }

    func testNoResultsIsEmptyNotError() throws {
        XCTAssertEqual(try OpenMeteoClient.parseCities(fixture("geocoding_empty")), [])
        XCTAssertThrowsError(try OpenMeteoClient.parseCities(Data("<html>".utf8)))
    }

    func testParsesRealForecastResponse() throws {
        let weather = try OpenMeteoClient.parseCurrent(fixture("forecast"), fetchedAt: Date())
        XCTAssertEqual(weather.weatherCode, 3)
        XCTAssertEqual(weather.condition, .overcast)
        XCTAssertTrue(weather.isDay)
        XCTAssertGreaterThan(weather.windSpeed, 0)
    }

    func testPrecipitationIsConvertedFromFifteenMinutesToHourly() throws {
        let weather = try OpenMeteoClient.parseCurrent(fixture("forecast_snow"), fetchedAt: Date())
        XCTAssertEqual(weather.precipitation, 1.2, accuracy: 0.001, "0,3 mm / 15 min = 1,2 mm/h")
        XCTAssertEqual(weather.snowfall, 2.8, accuracy: 0.001)
        XCTAssertEqual(weather.condition, .snow(.heavy))
        XCTAssertFalse(weather.isDay)
        XCTAssertEqual(weather.temperature, -3.4)
    }

    func testMissingFieldsAreRejected() {
        XCTAssertThrowsError(try OpenMeteoClient.parseCurrent(Data(#"{"current":{"temperature_2m":1}}"#.utf8), fetchedAt: Date()))
        XCTAssertThrowsError(try OpenMeteoClient.parseCurrent(Data(#"{"error":true,"reason":"x"}"#.utf8), fetchedAt: Date()))
    }
}

final class WeatherEffectTests: XCTestCase {
    private func weather(code: Int, precipitation: Double = 0, snowfall: Double = 0) -> CurrentWeather {
        CurrentWeather(temperature: 0, weatherCode: code, precipitation: precipitation, snowfall: snowfall,
                       windSpeed: 0, windDirection: 0, isDay: true, fetchedAt: Date())
    }

    func testWMOCodes() {
        XCTAssertEqual(WeatherCondition(wmoCode: 2), .partlyCloudy)
        XCTAssertEqual(WeatherCondition(wmoCode: 48), .fog)
        XCTAssertEqual(WeatherCondition(wmoCode: 63), .rain(.moderate))
        XCTAssertEqual(WeatherCondition(wmoCode: 82), .rain(.heavy))
        XCTAssertEqual(WeatherCondition(wmoCode: 71), .snow(.light))
        XCTAssertEqual(WeatherCondition(wmoCode: 86), .snow(.heavy))
        XCTAssertEqual(WeatherCondition(wmoCode: 99), .thunderstorm(hail: true))
        XCTAssertEqual(WeatherCondition(wmoCode: 1234), .overcast, "Nieznany kod → pochmurno, bez efektu")
    }

    func testEffectsFollowWeather() {
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 0)), .none)
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 3)), .none)
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 45)), .fog(intensity: 0.6))
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 61)), .rain(intensity: 0.35))
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 71)), .snow(intensity: 0.35))
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 75)), .snow(intensity: 1))
        if case let .storm(intensity) = ScreenEffect.forWeather(weather(code: 95)) {
            XCTAssertGreaterThanOrEqual(intensity, 0.8)
        } else {
            XCTFail("Burza")
        }
    }

    func testMeasuredPrecipitationRaisesIntensity() {
        // Kod mówi „lekki deszcz”, ale pomiar 4 mm/h to ulewa.
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 61, precipitation: 4)), .rain(intensity: 1))
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 71, snowfall: 2.5)), .snow(intensity: 1))
    }

    func testWindSlant() {
        XCTAssertEqual(Wind.slant(speedKmh: 50, fromDirection: 270), 1, accuracy: 0.001, "Z zachodu → w prawo")
        XCTAssertEqual(Wind.slant(speedKmh: 50, fromDirection: 90), -1, accuracy: 0.001, "Ze wschodu → w lewo")
        XCTAssertEqual(Wind.slant(speedKmh: 25, fromDirection: 270), 0.5, accuracy: 0.001)
        XCTAssertEqual(Wind.slant(speedKmh: 80, fromDirection: 0), 0, accuracy: 0.001, "Z północy → bez przechyłu")
        XCTAssertEqual(Wind.slant(speedKmh: 200, fromDirection: 270), 1, accuracy: 0.001, "Ograniczone do 1")
    }
}

final class EmitterSpecTests: XCTestCase {
    let screen = CGSize(width: 1440, height: 900)

    func testNoEffectNoEmitters() {
        XCTAssertTrue(EmitterSpec.specs(for: .none, screen: screen, strength: 1, slant: 0).isEmpty)
        XCTAssertTrue(EmitterSpec.specs(for: .snow(intensity: 1), screen: .zero, strength: 1, slant: 0).isEmpty)
        XCTAssertTrue(EmitterSpec.specs(for: .snow(intensity: 1), screen: screen, strength: 0, slant: 0).isEmpty)
    }

    func testSnowHasTwoDepthLayersFallingDown() throws {
        let specs = EmitterSpec.specs(for: .snow(intensity: 1), screen: screen, strength: 1, slant: 0)
        XCTAssertEqual(specs.count, 2)
        for spec in specs {
            XCTAssertEqual(spec.longitude, EmitterSpec.down, accuracy: 0.0001, "Prosto w dół bez wiatru")
            XCTAssertEqual(spec.source, .top)
            XCTAssertLessThanOrEqual(spec.scale + spec.scaleRange, 0.5, "Płatki nie za duże")
        }
        let near = try XCTUnwrap(specs.max { $0.scale < $1.scale })
        let far = try XCTUnwrap(specs.min { $0.scale < $1.scale })
        XCTAssertGreaterThan(near.velocity, far.velocity, "Bliższe płatki szybsze — głębia")
    }

    /// Regresja: deszcz był widoczny tylko u góry ekranu. Najwolniejsza, najkrócej żyjąca cząsteczka
    /// musi przelecieć cały ekran (od źródła 40 pt nad górną krawędzią do dołu) — dla każdego efektu i wysokości.
    func testEveryParticleCrossesWholeScreen() {
        for height in [CGFloat(600), 900, 982, 1440, 2160] {
            let size = CGSize(width: 1440, height: height)
            for effect in [ScreenEffect.rain(intensity: 0.35), .rain(intensity: 1), .storm(intensity: 1), .snow(intensity: 0.35), .snow(intensity: 1)] {
                for slant in [-1.0, 0, 1] {
                    for spec in EmitterSpec.specs(for: effect, screen: size, strength: 1, slant: slant) {
                        XCTAssertGreaterThanOrEqual(spec.minimumFallDistance, height + 40, "\(effect) wysokość \(height) wiatr \(slant)")
                    }
                }
            }
        }
    }

    func testRainAcceleratesDownward() throws {
        let spec = try XCTUnwrap(EmitterSpec.specs(for: .rain(intensity: 1), screen: screen, strength: 1, slant: 0).first)
        XCTAssertLessThan(spec.yAcceleration, -1000, "Grawitacja w dół")
        XCTAssertEqual(spec.xAcceleration, 0, accuracy: 0.001)
        XCTAssertEqual(EmitterSpec.fallTime(distance: 1000, velocity: 0, gravity: 2000), 1, accuracy: 0.0001)
    }

    func testIntensityStrengthAndScreenWidthScaleDensity() {
        func rate(_ effect: ScreenEffect, strength: Double = 1, width: CGFloat = 1440) -> Float {
            EmitterSpec.specs(for: effect, screen: CGSize(width: width, height: 900), strength: strength, slant: 0)
                .reduce(0) { $0 + $1.birthRate }
        }
        XCTAssertGreaterThan(rate(.rain(intensity: 1)), rate(.rain(intensity: 0.35)))
        XCTAssertEqual(rate(.snow(intensity: 0.5), strength: 2), rate(.snow(intensity: 1)), accuracy: 0.01)
        XCTAssertEqual(rate(.rain(intensity: 1), width: 2880), rate(.rain(intensity: 1)) * 2, accuracy: 0.01, "Szerszy ekran — więcej kropli, ta sama gęstość")
        XCTAssertGreaterThan(rate(.storm(intensity: 1)), rate(.rain(intensity: 1)))
    }

    func testWindTiltsRain() throws {
        let right = try XCTUnwrap(EmitterSpec.specs(for: .rain(intensity: 1), screen: screen, strength: 1, slant: 1).first)
        let left = try XCTUnwrap(EmitterSpec.specs(for: .rain(intensity: 1), screen: screen, strength: 1, slant: -1).first)
        XCTAssertGreaterThan(EmitterSpec.screenDirection(longitude: right.longitude).right, 0, "Wiatr z zachodu — w prawo")
        XCTAssertLessThan(EmitterSpec.screenDirection(longitude: left.longitude).right, 0)
        if case let .raindrop(slant) = right.particle {
            XCTAssertEqual(CGFloat(slant), right.longitude - EmitterSpec.down, accuracy: 0.0001, "Smuga obrócona zgodnie z torem kropli")
        } else {
            XCTFail("Kropla")
        }
    }

    func testLightningOnlyInStorm() {
        XCTAssertTrue(EmitterSpec.hasLightning(.storm(intensity: 1)))
        XCTAssertFalse(EmitterSpec.hasLightning(.rain(intensity: 1)))
    }

    func testParticleImagesAreGenerated() {
        XCTAssertNotNil(ParticleImages.snowflake)
        XCTAssertNotNil(ParticleImages.fogBlob)
        XCTAssertNotNil(ParticleImages.raindrop(slant: 0.3))
        XCTAssertNotNil(ParticleImages.raindrop(slant: -0.45))
    }
}

@MainActor
final class AppModelTests: XCTestCase {
    struct FakeWeather: WeatherProviding {
        var result: CurrentWeather
        func searchCities(_ query: String) async throws -> [City] { [] }
        func currentWeather(for city: City) async throws -> CurrentWeather { result }
    }

    func testCityWeatherPreviewAndToggle() async throws {
        let suite = "FlurryTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let snow = CurrentWeather(temperature: -2, weatherCode: 73, precipitation: 0.8, snowfall: 1, windSpeed: 25,
                                  windDirection: 270, isDay: true, fetchedAt: Date())
        let model = AppModel(client: FakeWeather(result: snow), defaults: defaults)
        XCTAssertEqual(model.activeEffect, .none, "Bez miasta — bez pogody")

        model.select(City(name: "Kraków", region: nil, country: "Polska", latitude: 50.06, longitude: 19.94))
        await model.refresh()
        XCTAssertEqual(model.activeEffect, .snow(intensity: 0.65))
        XCTAssertEqual(model.menuTitle, "-2°")
        XCTAssertEqual(model.slant, 0.5, accuracy: 0.001)

        model.preview = .storm
        XCTAssertEqual(model.activeEffect, .storm(intensity: 1), "Podgląd ma pierwszeństwo")
        model.preview = nil
        model.effectsEnabled = false
        XCTAssertEqual(model.activeEffect, .none)

        // Miasto i ostatnia pogoda zapamiętane między uruchomieniami.
        let reloaded = AppModel(client: FakeWeather(result: snow), defaults: defaults)
        XCTAssertEqual(reloaded.city?.name, "Kraków")
        XCTAssertEqual(reloaded.weather?.weatherCode, 73)
        XCTAssertFalse(reloaded.effectsEnabled)
    }
}
