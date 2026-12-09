import AppKit
import Observation
import ServiceManagement

@Observable
@MainActor
final class AppModel {
    /// Podgląd efektu wybrany ręcznie (nil = według pogody).
    enum Preview: String, CaseIterable, Identifiable {
        case snow, rain, storm, fog, leaves, sunshine
        var id: String { rawValue }

        var effect: ScreenEffect {
            switch self {
            case .snow: .snow(intensity: 0.8)
            case .rain: .rain(intensity: 0.7)
            case .storm: .storm(intensity: 1)
            case .fog: .fog(intensity: 0.8)
            case .leaves: .leaves(intensity: 0.8)
            case .sunshine: .sunshine(intensity: 1)
            }
        }

        var symbol: String {
            switch self {
            case .snow: "snowflake"
            case .rain: "cloud.rain.fill"
            case .storm: "cloud.bolt.rain.fill"
            case .fog: "cloud.fog.fill"
            case .leaves: "leaf.fill"
            case .sunshine: "sun.max.fill"
            }
        }

        var title: String { effect.title }
    }

    private(set) var city: City?
    private(set) var weather: CurrentWeather?
    private(set) var isRefreshing = false
    var errorMessage: String?

    var preview: Preview? { didSet { applyEffect() } }
    var effectsEnabled: Bool { didSet { save("effectsEnabled", effectsEnabled); applyEffect() } }
    var strength: Double { didSet { save("strength", strength); applyEffect() } }
    var opacity: Double { didSet { save("opacity", opacity); applyEffect() } }
    var hideInFullScreen: Bool { didSet { save("hideInFullScreen", hideInFullScreen); applyEffect() } }
    var pauseOnBattery: Bool { didSet { save("pauseOnBattery", pauseOnBattery); applyEffect() } }
    var placement: EffectPlacement { didSet { save("placement", placement.rawValue); applyEffect() } }
    /// Efekty pory roku: jesienne liście przy wietrze, refleksy w słoneczny dzień.
    var seasonalEffects: Bool { didSet { save("seasonalEffects", seasonalEffects); applyEffect() } }
    var launchAtLogin = SMAppService.mainApp.status == .enabled
    let updates = UpdateChecker(repository: "Flurry")

    @ObservationIgnored let client: WeatherProviding
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let overlay = EffectOverlayController()
    @ObservationIgnored let power = PowerMonitor()
    @ObservationIgnored private var refreshTimer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    private(set) var screensAsleep = false

    static let refreshInterval: TimeInterval = 15 * 60

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init(client: WeatherProviding = OpenMeteoClient(), defaults: UserDefaults = .standard) {
        // Dane sprzed zmiany nazwy aplikacji — tylko w prawdziwej aplikacji, przed odczytem ustawień.
        if defaults === UserDefaults.standard && !Self.isRunningTests { LegacyMigration.runAll() }
        self.client = client
        self.defaults = defaults
        effectsEnabled = defaults.object(forKey: "effectsEnabled") as? Bool ?? true
        strength = defaults.object(forKey: "strength") as? Double ?? 1
        opacity = defaults.object(forKey: "opacity") as? Double ?? 0.85
        hideInFullScreen = defaults.object(forKey: "hideInFullScreen") as? Bool ?? true
        pauseOnBattery = defaults.object(forKey: "pauseOnBattery") as? Bool ?? false
        placement = defaults.string(forKey: "placement").flatMap(EffectPlacement.init(rawValue:)) ?? .aboveWindows
        seasonalEffects = defaults.object(forKey: "seasonalEffects") as? Bool ?? true
        if let data = defaults.data(forKey: "city") { city = try? JSONDecoder().decode(City.self, from: data) }
        if let data = defaults.data(forKey: "weather") { weather = try? JSONDecoder().decode(CurrentWeather.self, from: data) }

        guard !Self.isRunningTests else { return }
        updates.startAutomaticChecks()
        overlay.start()
        power.onChange = { [weak self] in self?.applyEffect() }
        power.start()
        startTimers()
        applyEffect()
        Task { await refresh() }
    }

    // MARK: Wyliczenia

    /// Efekt wynikający z pogody (bez podglądu i bez wstrzymań).
    var weatherEffect: ScreenEffect {
        weather.map { ScreenEffect.forWeather($0, date: Date(), seasonal: seasonalEffects) } ?? .none
    }

    var isPaused: Bool {
        screensAsleep || power.isLowPowerMode || (pauseOnBattery && power.isOnBattery)
    }

    /// Efekt faktycznie pokazywany na ekranie.
    var activeEffect: ScreenEffect {
        guard effectsEnabled, !isPaused else { return .none }
        return preview?.effect ?? weatherEffect
    }

    var slant: Double {
        guard let weather else { return 0.15 }
        return Wind.slant(speedKmh: weather.windSpeed, fromDirection: weather.windDirection)
    }

    var menuTitle: String {
        guard let weather else { return "" }
        return "\(Int(weather.temperature.rounded()))°"
    }

    var menuSymbol: String {
        weather.map { $0.condition.symbol(isDay: $0.isDay) } ?? "cloud.sun"
    }

    // MARK: Akcje

    func select(_ city: City) {
        self.city = city
        weather = nil
        defaults.set(try? JSONEncoder().encode(city), forKey: "city")
        defaults.removeObject(forKey: "weather")
        applyEffect()
        Task { await refresh() }
    }

    func refresh() async {
        guard let city, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let current = try await client.currentWeather(for: city)
            weather = current
            errorMessage = nil
            defaults.set(try? JSONEncoder().encode(current), forKey: "weather")
        } catch {
            // Zostaje ostatnia znana pogoda; pokazujemy błąd.
            errorMessage = error.localizedDescription
        }
        applyEffect()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            errorMessage = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func applyEffect() {
        guard !Self.isRunningTests else { return }
        overlay.apply(.init(effect: activeEffect, strength: strength, slant: slant, opacity: opacity,
                            hideInFullScreen: hideInFullScreen, placement: placement))
    }

    func shutdown() {
        overlay.stopAll()
    }

    // MARK: Prywatne

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: key)
    }

    private func startTimers() {
        let timer = Timer(timeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.refresh() } }
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer

        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.refresh() } }
        })
        observers.append(center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensAsleep = true; self?.applyEffect() }
        })
        observers.append(center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensAsleep = false; self?.applyEffect() }
        })
    }
}
