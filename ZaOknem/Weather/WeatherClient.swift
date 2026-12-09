import Foundation

protocol WeatherProviding: Sendable {
    func searchCities(_ query: String) async throws -> [City]
    func currentWeather(for city: City) async throws -> CurrentWeather
}

enum WeatherError: LocalizedError, Equatable {
    case network(String)
    case badResponse(Int)
    case invalidData

    var errorDescription: String? {
        switch self {
        case let .network(message): String(localized: "Brak połączenia z serwisem pogody: \(message)")
        case let .badResponse(code): String(localized: "Serwis pogody odpowiedział błędem (HTTP \(code)).")
        case .invalidData: String(localized: "Serwis pogody zwrócił nieprawidłowe dane.")
        }
    }
}

/// Open-Meteo: darmowe API bez klucza. Wysyłamy tylko nazwę miasta (wyszukiwanie) i jego współrzędne.
struct OpenMeteoClient: WeatherProviding {
    var session: URLSession = .shared

    func searchCities(_ query: String) async throws -> [City] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "pl"),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = components?.url else { return [] }
        return try Self.parseCities(try await get(url))
    }

    func currentWeather(for city: City) async throws -> CurrentWeather {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            // Współrzędne zaokrąglone do ~1 km — wystarczy do pogody.
            URLQueryItem(name: "latitude", value: String(format: "%.2f", city.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", city.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,precipitation,snowfall,wind_speed_10m,wind_direction_10m,is_day"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        guard let url = components?.url else { throw WeatherError.invalidData }
        return try Self.parseCurrent(try await get(url), fetchedAt: Date())
    }

    private func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("ZaOknem/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw WeatherError.badResponse(http.statusCode)
            }
            return data
        } catch let error as WeatherError {
            throw error
        } catch {
            throw WeatherError.network(error.localizedDescription)
        }
    }

    // MARK: Parsowanie

    static func parseCities(_ data: Data) throws -> [City] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw WeatherError.invalidData }
        let results = root["results"] as? [[String: Any]] ?? [] // brak wyników = brak klucza
        return results.compactMap { item in
            guard let name = item["name"] as? String,
                  let latitude = (item["latitude"] as? NSNumber)?.doubleValue,
                  let longitude = (item["longitude"] as? NSNumber)?.doubleValue else { return nil }
            return City(name: name, region: item["admin1"] as? String, country: item["country"] as? String,
                        latitude: latitude, longitude: longitude)
        }
    }

    static func parseCurrent(_ data: Data, fetchedAt: Date) throws -> CurrentWeather {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any],
              let temperature = (current["temperature_2m"] as? NSNumber)?.doubleValue,
              let code = (current["weather_code"] as? NSNumber)?.intValue else { throw WeatherError.invalidData }
        func number(_ key: String) -> Double { (current[key] as? NSNumber)?.doubleValue ?? 0 }
        // Opad w bloku `current` to suma z ostatniego interwału (zwykle 900 s) — przeliczamy na godzinę.
        let interval = max(60, number("interval") > 0 ? number("interval") : 3600)
        let perHour = 3600 / interval
        return CurrentWeather(
            temperature: temperature,
            weatherCode: code,
            precipitation: number("precipitation") * perHour,
            snowfall: number("snowfall") * perHour,
            windSpeed: number("wind_speed_10m"),
            windDirection: number("wind_direction_10m"),
            isDay: (current["is_day"] as? NSNumber)?.intValue != 0,
            fetchedAt: fetchedAt
        )
    }
}
