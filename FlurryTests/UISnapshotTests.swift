import AppKit
import SwiftUI
import XCTest
@testable import Flurry

/// Zrzuty ekranów interfejsu do PNG — do przeglądania wyglądu bez klikania po aplikacji.
/// Uruchamiane tylko na żądanie: `TEST_RUNNER_UI_SNAPSHOT_DIR=/ścieżka xcodebuild test -only-testing:FlurryTests/UISnapshotTests`.
@MainActor
final class UISnapshotTests: XCTestCase {
    struct Client: WeatherProviding {
        func searchCities(_ query: String) async throws -> [City] {
            [City(name: "Kraków", region: "Małopolskie", country: "Polska", latitude: 50.06, longitude: 19.94),
             City(name: "Krakow am See", region: "Meklemburgia", country: "Niemcy", latitude: 53.65, longitude: 12.27)]
        }
        func currentWeather(for city: City) async throws -> CurrentWeather {
            let now = Date()
            let codes = [71, 73, 73, 75, 3, 2]
            let hourly = (0..<8).map { i in
                HourlyForecast(date: now.addingTimeInterval(Double(i) * 3600), temperature: -1.5 - Double(i % 3),
                               weatherCode: codes[i % codes.count], precipitationProbability: [80, 90, 70, 40, 10, 0][i % 6], precipitation: 0.4)
            }
            return CurrentWeather(temperature: -2.4, weatherCode: 73, precipitation: 0.6, snowfall: 0.8, windSpeed: 14,
                                  windDirection: 270, isDay: true, fetchedAt: now.addingTimeInterval(-240), hourly: hourly)
        }
    }

    func testSnapshots() async throws {
        guard let dir = ProcessInfo.processInfo.environment["UI_SNAPSHOT_DIR"] else {
            throw XCTSkip("Ustaw TEST_RUNNER_UI_SNAPSHOT_DIR, żeby zrobić zrzuty.")
        }
        let defaults = UserDefaults(suiteName: "flurry.snapshots.\(UUID().uuidString)")!
        let empty = AppModel(client: Client(), defaults: defaults)
        try Snapshot.render(MenuView().environment(empty), width: 340, to: dir, name: "flurry-menu-empty")

        let model = AppModel(client: Client(), defaults: defaults)
        model.select(try await Client().searchCities("Kraków")[0])
        try await Task.sleep(for: .milliseconds(300))
        await model.refresh()
        try Snapshot.render(MenuView().environment(model), width: 340, to: dir, name: "flurry-menu")
        try Snapshot.render(SettingsView().environment(model), width: 520, to: dir, name: "flurry-settings")
    }
}

/// Renderuje widok SwiftUI w ukrytym oknie (ciemny wygląd) i zapisuje PNG w skali 2×.
@MainActor
enum Snapshot {
    static func render<V: View>(_ view: V, width: CGFloat, height: CGFloat? = nil, to dir: String, name: String) throws {
        let language = ProcessInfo.processInfo.environment["UI_SNAPSHOT_LANGUAGE"]
        let root = view.environment(\.locale, language.map { Locale(identifier: $0) } ?? .current)
            .environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        let host = NSHostingView(rootView: root)
        host.appearance = NSAppearance(named: .darkAqua)
        host.frame = CGRect(x: 0, y: 0, width: width, height: height ?? 100)
        if height == nil {
            host.layoutSubtreeIfNeeded()
            host.frame.size.height = max(100, host.fittingSize.height)
        }
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        let scale: CGFloat = 2
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * scale), pixelsHigh: Int(host.bounds.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        window.orderOut(nil)
        let url = URL(fileURLWithPath: dir).appending(path: name + ".png")
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }
}
