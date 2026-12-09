import Foundation

/// Jednorazowe przeniesienie ustawień z czasów, gdy aplikacja nazywała się „Za Oknem” (com.local.zaoknem).
enum LegacyMigration {
    static let oldBundleID = "com.local.zaoknem"
    static let flagKey = "migratedFromZaOknem"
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
        migrateDefaults(from: UserDefaults(suiteName: oldBundleID), to: .standard, keys: defaultsKeys, flag: flagKey)
    }
}
