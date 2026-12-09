import XCTest
@testable import Flurry

final class ForecastTests: XCTestCase {
    private func hour(_ offset: Double, code: Int, probability: Int = 80, precipitation: Double = 0.5, from now: Date) -> HourlyForecast {
        HourlyForecast(date: now.addingTimeInterval(offset * 3600), temperature: 0, weatherCode: code,
                       precipitationProbability: probability, precipitation: precipitation)
    }

    private func weather(code: Int, hourly: [HourlyForecast]) -> CurrentWeather {
        var weather = CurrentWeather(temperature: 0, weatherCode: code, precipitation: 0, snowfall: 0, windSpeed: 0,
                                     windDirection: 0, isDay: true, fetchedAt: Date())
        weather.hourly = hourly
        return weather
    }

    func testParsesRealHourlyForecast() throws {
        let data = try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: "forecast_hourly", withExtension: "json")))
        let weather = try OpenMeteoClient.parseCurrent(data, fetchedAt: Date())
        let hourly = try XCTUnwrap(weather.hourly)
        XCTAssertEqual(hourly.count, 8)
        XCTAssertEqual(hourly[1].date.timeIntervalSince(hourly[0].date), 3600, "Kolejne godziny")
        // Czas lokalny Warszawy (UTC+1): „2026-12-09T12:00” = 11:00 UTC.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(utc.component(.hour, from: hourly[0].date), 11)
    }

    func testOldSavedWeatherWithoutHourlyStillDecodes() throws {
        let old = #"{"temperature":1,"weatherCode":3,"precipitation":0,"snowfall":0,"windSpeed":5,"windDirection":90,"isDay":true,"fetchedAt":0}"#
        let decoded = try JSONDecoder().decode(CurrentWeather.self, from: Data(old.utf8))
        XCTAssertNil(decoded.hourly)
    }

    func testMessages() {
        let now = Date()
        XCTAssertEqual(ForecastSummary.message(current: weather(code: 3, hourly: [hour(0, code: 3, probability: 0, precipitation: 0, from: now),
                                                                                  hour(2, code: 73, from: now)]), now: now),
                       "Za ~2 h zacznie padać śnieg.")
        XCTAssertEqual(ForecastSummary.message(current: weather(code: 3, hourly: [hour(1, code: 61, from: now)]), now: now),
                       "W ciągu godziny zacznie padać deszcz.")
        XCTAssertEqual(ForecastSummary.message(current: weather(code: 63, hourly: [hour(0, code: 63, from: now), hour(3, code: 3, probability: 10, precipitation: 0, from: now)]), now: now),
                       "Przestanie padać za ~3 h.")
        XCTAssertEqual(ForecastSummary.message(current: weather(code: 63, hourly: [hour(1, code: 63, from: now), hour(2, code: 65, from: now)]), now: now),
                       "Opady utrzymają się przez najbliższe godziny.")
        XCTAssertEqual(ForecastSummary.message(current: weather(code: 0, hourly: [hour(1, code: 61, probability: 20, precipitation: 0, from: now)]), now: now),
                       "Bez opadów w najbliższych godzinach.", "Mała szansa i brak opadu = nie zapowiadamy")
    }
}

final class SeasonsTests: XCTestCase {
    private func weather(code: Int, wind: Double, isDay: Bool = true) -> CurrentWeather {
        CurrentWeather(temperature: 10, weatherCode: code, precipitation: 0, snowfall: 0, windSpeed: wind,
                       windDirection: 270, isDay: isDay, fetchedAt: Date())
    }

    private func date(month: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: 15, hour: 12))!
    }

    func testAutumnWindBringsLeaves() {
        let effect = ScreenEffect.forWeather(weather(code: 3, wind: 35), date: date(month: 10), seasonal: true)
        if case let .leaves(intensity) = effect {
            XCTAssertEqual(intensity, 0.8, accuracy: 0.001)
        } else {
            XCTFail("Jesień + wiatr = liście, było \(effect)")
        }
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 3, wind: 35), date: date(month: 5), seasonal: true), .none, "Maj — bez liści")
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 3, wind: 8), date: date(month: 10), seasonal: true), .none, "Bez wiatru — bez liści")
    }

    func testSunshineOnlyByDayAndPrecipitationWins() {
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 0, wind: 0), date: date(month: 7), seasonal: true), .sunshine(intensity: 1))
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 0, wind: 0, isDay: false), date: date(month: 7), seasonal: true), .none)
        XCTAssertEqual(ScreenEffect.forWeather(weather(code: 0, wind: 0), date: date(month: 7), seasonal: false), .none, "Wyłączone pory roku")
        if case .snow = ScreenEffect.forWeather(weather(code: 73, wind: 40), date: date(month: 11), seasonal: true) {} else {
            XCTFail("Opad ma pierwszeństwo przed liśćmi")
        }
    }

    func testLeavesCrossScreenAndImagesExist() {
        let size = CGSize(width: 1440, height: 900)
        for slant in [-1.0, 0, 1] {
            let specs = EmitterSpec.specs(for: .leaves(intensity: 1), screen: size, strength: 1, slant: slant)
            XCTAssertEqual(specs.count, 3, "Trzy kolory liści")
            for spec in specs {
                XCTAssertGreaterThanOrEqual(spec.minimumFallDistance, size.height + 40)
            }
        }
        XCTAssertFalse(EmitterSpec.specs(for: .sunshine(intensity: 1), screen: size, strength: 1, slant: 0).isEmpty)
        for color in 0..<3 { XCTAssertNotNil(ParticleImages.leaf(color: color)) }
        XCTAssertNotNil(ParticleImages.glint)
    }
}
