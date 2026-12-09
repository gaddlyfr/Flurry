import Foundation

/// Jednorazowe przeniesienie ustawień z poprzednich nazw aplikacji:
/// „MacSky” (com.local.macsky, do 1.2.0) i „Za Oknem” (com.local.zaoknem, do 1.0.0).
enum LegacyMigration {
    /// Poprzednie wersje — od najnowszej (jej ustawienia mają pierwszeństwo).
    static let previousApps: [(bundleID: String, flagKey: String)] = [
        ("com.local.macsky", "migratedFromMacSky"),
        ("com.local.zaoknem", "migratedFromZaOknem"),
    ]
    static let oldBundleID = "com.local.zaoknem"
    static let defaultsKeys = ["effectsEnabled", "strength", "opacity", "hideInFullScreen", "pauseOnBattery", "placement", "city", "weather", "seasonalEffects"]

    /// Kopiuje wybrane klucze ze starej domeny UserDefaults (tylko te, których nie ma w nowej). Uruchamia się raz.
    @discardableResult
    static func migrateDefaults(from old: UserDefaults?, to new: UserDefaults, keys: [String], flag: String) -> Int {
        guard !new.bool(forKey: flag) else { return 0 }
        defer { new.set(true, forKey: flag) }
        guard let old else { return 0 }
        var copied = 0
        for key in keys where new.object(forKey: key) == nil {
            if let value = old.object(forKey: key) {
                new.set(value, forKey: key)
                copied += 1
            }
        }
        return copied
    }

    static func runAll() {
        for app in previousApps {
            migrateDefaults(from: UserDefaults(suiteName: app.bundleID), to: .standard, keys: defaultsKeys, flag: app.flagKey)
        }
    }
}
