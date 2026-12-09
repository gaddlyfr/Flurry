import Foundation

/// Krótka zapowiedź na najbliższe godziny, np. „Za ~2 h zacznie padać śnieg”.
enum ForecastSummary {
    /// Opad uznajemy za pewny przy kodzie opadu i (prawdopodobieństwie ≥ 50% lub zmierzonym opadzie).
    static func isWet(_ hour: HourlyForecast) -> Bool {
        guard ScreenEffect.isPrecipitation(hour.condition) else { return false }
        return hour.precipitationProbability >= 50 || hour.precipitation >= 0.1
    }

    static func message(current: CurrentWeather, now: Date) -> String {
        let upcoming = (current.hourly ?? []).filter { $0.date.addingTimeInterval(3600) > now }
        let raining = ScreenEffect.isPrecipitation(current.condition)

        if raining {
            if let dry = upcoming.first(where: { !isWet($0) && $0.date > now }) {
                let hours = hoursUntil(dry.date, now: now)
                return hours <= 1
                    ? String(localized: "Przestanie padać w ciągu godziny.")
                    : String(localized: "Przestanie padać za ~\(hours) h.")
            }
            return upcoming.isEmpty ? current.condition.title : String(localized: "Opady utrzymają się przez najbliższe godziny.")
        }
        if let wet = upcoming.first(where: isWet) {
            let kind = wet.condition.precipitationName
            if wet.date <= now { return String(localized: "Zaraz może zacząć padać \(kind).") }
            let hours = hoursUntil(wet.date, now: now)
            return hours <= 1
                ? String(localized: "W ciągu godziny zacznie padać \(kind).")
                : String(localized: "Za ~\(hours) h zacznie padać \(kind).")
        }
        return String(localized: "Bez opadów w najbliższych godzinach.")
    }

    static func hoursUntil(_ date: Date, now: Date) -> Int {
        Int((date.timeIntervalSince(now) / 3600).rounded())
    }
}

extension ScreenEffect {
    static func isPrecipitation(_ condition: WeatherCondition) -> Bool {
        switch condition {
        case .drizzle, .rain, .freezingRain, .snow, .thunderstorm: true
        case .clear, .partlyCloudy, .overcast, .fog: false
        }
    }
}

extension WeatherCondition {
    /// Rodzaj opadu w mianowniku: „śnieg”, „deszcz”…
    var precipitationName: String {
        switch self {
        case .snow: String(localized: "śnieg")
        case .thunderstorm: String(localized: "deszcz z burzą")
        case .freezingRain: String(localized: "marznący deszcz")
        case .drizzle: String(localized: "mżawka")
        default: String(localized: "deszcz")
        }
    }
}

