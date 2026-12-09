import Foundation

/// Miasto wybrane przez użytkownika (z wyszukiwarki Open-Meteo).
struct City: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { "\(latitude),\(longitude)" }
    let name: String
    let region: String?
    let country: String?
    let latitude: Double
    let longitude: Double

    var subtitle: String {
        [region, country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Aktualna pogoda.
struct CurrentWeather: Codable, Equatable, Sendable {
    let temperature: Double
    let weatherCode: Int
    /// Opad w mm/h (deszcz + śnieg w ekwiwalencie wody), przeliczony z interwału Open-Meteo.
    let precipitation: Double
    /// Śnieg w cm/h.
    let snowfall: Double
    /// Wiatr w km/h.
    let windSpeed: Double
    /// Kierunek, z którego wieje (stopnie meteorologiczne, 0 = z północy, 270 = z zachodu).
    let windDirection: Double
    let isDay: Bool
    let fetchedAt: Date
    /// Prognoza na najbliższe godziny (nil w danych zapisanych przez starsze wersje).
    var hourly: [HourlyForecast]? = nil

    var condition: WeatherCondition { WeatherCondition(wmoCode: weatherCode) }
}

/// Prognoza na jedną godzinę.
struct HourlyForecast: Codable, Equatable, Sendable, Identifiable {
    var id: Date { date }
    let date: Date
    let temperature: Double
    let weatherCode: Int
    /// Prawdopodobieństwo opadu w %.
    let precipitationProbability: Int
    /// Opad w mm w tej godzinie.
    let precipitation: Double

    var condition: WeatherCondition { WeatherCondition(wmoCode: weatherCode) }
}

/// Uproszczony stan pogody na podstawie kodu WMO z Open-Meteo.
enum WeatherCondition: Equatable, Sendable {
    case clear
    case partlyCloudy
    case overcast
    case fog
    case drizzle(Intensity)
    case rain(Intensity)
    case freezingRain(Intensity)
    case snow(Intensity)
    case thunderstorm(hail: Bool)

    enum Intensity: Int, Comparable, Sendable {
        case light = 1, moderate, heavy
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    init(wmoCode code: Int) {
        switch code {
        case 0: self = .clear
        case 1, 2: self = .partlyCloudy
        case 3: self = .overcast
        case 45, 48: self = .fog
        case 51: self = .drizzle(.light)
        case 53: self = .drizzle(.moderate)
        case 55: self = .drizzle(.heavy)
        case 56: self = .freezingRain(.light)
        case 57: self = .freezingRain(.heavy)
        case 61, 80: self = .rain(.light)
        case 63, 81: self = .rain(.moderate)
        case 65, 82: self = .rain(.heavy)
        case 66: self = .freezingRain(.light)
        case 67: self = .freezingRain(.heavy)
        case 71, 85: self = .snow(.light)
        case 73, 77: self = .snow(.moderate)
        case 75, 86: self = .snow(.heavy)
        case 95: self = .thunderstorm(hail: false)
        case 96, 99: self = .thunderstorm(hail: true)
        default: self = .overcast
        }
    }

    var title: String {
        switch self {
        case .clear: String(localized: "Bezchmurnie")
        case .partlyCloudy: String(localized: "Częściowe zachmurzenie")
        case .overcast: String(localized: "Pochmurno")
        case .fog: String(localized: "Mgła")
        case let .drizzle(i): i == .heavy ? String(localized: "Gęsta mżawka") : String(localized: "Mżawka")
        case let .rain(i):
            switch i {
            case .light: String(localized: "Lekki deszcz")
            case .moderate: String(localized: "Deszcz")
            case .heavy: String(localized: "Ulewa")
            }
        case .freezingRain: String(localized: "Marznący deszcz")
        case let .snow(i):
            switch i {
            case .light: String(localized: "Lekki śnieg")
            case .moderate: String(localized: "Śnieg")
            case .heavy: String(localized: "Śnieżyca")
            }
        case let .thunderstorm(hail): hail ? String(localized: "Burza z gradem") : String(localized: "Burza")
        }
    }

    func symbol(isDay: Bool) -> String {
        switch self {
        case .clear: isDay ? "sun.max.fill" : "moon.stars.fill"
        case .partlyCloudy: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case .overcast: "cloud.fill"
        case .fog: "cloud.fog.fill"
        case .drizzle: "cloud.drizzle.fill"
        case let .rain(i): i == .heavy ? "cloud.heavyrain.fill" : "cloud.rain.fill"
        case .freezingRain: "cloud.sleet.fill"
        case .snow: "cloud.snow.fill"
        case .thunderstorm: "cloud.bolt.rain.fill"
        }
    }
}

/// Efekt rysowany na ekranie.
enum ScreenEffect: Equatable, Sendable {
    case none
    case snow(intensity: Double)
    case rain(intensity: Double)
    case storm(intensity: Double)
    case fog(intensity: Double)
    /// Jesienne liście przy wietrze.
    case leaves(intensity: Double)
    /// Słoneczny dzień: delikatne, ciepłe refleksy światła.
    case sunshine(intensity: Double)

    var title: String {
        switch self {
        case .none: String(localized: "Bez efektu")
        case .snow: String(localized: "Śnieg")
        case .rain: String(localized: "Deszcz")
        case .storm: String(localized: "Burza")
        case .fog: String(localized: "Mgła")
        case .leaves: String(localized: "Liście")
        case .sunshine: String(localized: "Słońce")
        }
    }

    var intensity: Double {
        switch self {
        case .none: 0
        case let .snow(i), let .rain(i), let .storm(i), let .fog(i), let .leaves(i), let .sunshine(i): i
        }
    }

    /// Efekt z uwzględnieniem pory roku: jesienią przy wietrze liście, w słoneczny dzień refleksy.
    static func forWeather(_ weather: CurrentWeather, date: Date, seasonal: Bool, calendar: Calendar = .current) -> ScreenEffect {
        let base = forWeather(weather)
        guard seasonal, base == .none else { return base }
        let month = calendar.component(.month, from: date)
        let isAutumn = (9...11).contains(month)
        if isAutumn, weather.windSpeed >= 15, weather.condition != .fog {
            return .leaves(intensity: min(1, 0.3 + (weather.windSpeed - 15) / 40))
        }
        if weather.isDay, weather.condition == .clear || weather.condition == .partlyCloudy {
            return .sunshine(intensity: weather.condition == .clear ? 1 : 0.6)
        }
        return .none
    }

    /// Efekt dla aktualnej pogody. Intensywność 0…1 — z kodu WMO, skorygowana pomiarem opadu.
    static func forWeather(_ weather: CurrentWeather) -> ScreenEffect {
        func level(_ intensity: WeatherCondition.Intensity) -> Double {
            switch intensity {
            case .light: 0.35
            case .moderate: 0.65
            case .heavy: 1.0
            }
        }
        switch weather.condition {
        case .clear, .partlyCloudy, .overcast:
            return .none
        case .fog:
            return .fog(intensity: 0.6)
        case let .drizzle(i):
            return .rain(intensity: level(i) * 0.6)
        case let .rain(i), let .freezingRain(i):
            // Pomiar mm/h (0,5 = słaby, 4+ = ulewa) może podnieść intensywność z kodu.
            let measured = min(1, weather.precipitation / 4)
            return .rain(intensity: max(level(i), measured))
        case let .snow(i):
            let measured = min(1, weather.snowfall / 2.5)
            return .snow(intensity: max(level(i), measured))
        case .thunderstorm:
            return .storm(intensity: max(0.8, min(1, weather.precipitation / 4)))
        }
    }
}

/// Wiatr przeliczony na przechył opadów: -1 (w lewo) … 1 (w prawo).
enum Wind {
    static func slant(speedKmh: Double, fromDirection degrees: Double) -> Double {
        // Wiatr z zachodu (270°) pcha opady w prawo; ze wschodu (90°) w lewo. Siła rośnie do ~50 km/h.
        let horizontal = -sin(degrees * .pi / 180)
        let strength = min(1, max(0, speedKmh) / 50)
        return (horizontal * strength * 1000).rounded() / 1000
    }
}
