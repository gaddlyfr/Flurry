import XCTest
@testable import Flurry

final class LegacyMigrationTests: XCTestCase {
    func testCityAndSettingsAreCarriedOver() throws {
        let oldSuite = "FlurryOld-\(UUID().uuidString)", newSuite = "FlurryNew-\(UUID().uuidString)"
        let old = try XCTUnwrap(UserDefaults(suiteName: oldSuite)), new = try XCTUnwrap(UserDefaults(suiteName: newSuite))
        defer { old.removePersistentDomain(forName: oldSuite); new.removePersistentDomain(forName: newSuite) }
        let city = City(name: "Kraków", region: nil, country: "Polska", latitude: 50.06, longitude: 19.94)
        old.set(try JSONEncoder().encode(city), forKey: "city")
        old.set("desktopOnly", forKey: "placement")
        old.set(0.5, forKey: "opacity")

        XCTAssertEqual(LegacyMigration.migrateDefaults(from: old, to: new, keys: LegacyMigration.defaultsKeys, flag: "flag"), 3)
        let model = MainActor.assumeIsolated { AppModel(defaults: new) }
        MainActor.assumeIsolated {
            XCTAssertEqual(model.city?.name, "Kraków")
            XCTAssertEqual(model.placement, .desktopOnly)
            XCTAssertEqual(model.opacity, 0.5)
        }
        XCTAssertEqual(LegacyMigration.oldBundleID, "com.local.zaoknem")
    }

    func testPreviousNamesNewestFirst() {
        XCTAssertEqual(LegacyMigration.previousApps.map(\.bundleID), ["com.local.macsky", "com.local.zaoknem"])
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.local.flurry")
    }

    func testNewerPreviousVersionWins() throws {
        let suites = (0..<3).map { "FlurryMig\($0)-\(UUID().uuidString)" }
        let d = try suites.map { try XCTUnwrap(UserDefaults(suiteName: $0)) }
        defer { suites.forEach { UserDefaults().removePersistentDomain(forName: $0) } }
        let (macSky, zaOknem, flurry) = (d[0], d[1], d[2])
        macSky.set(0.7, forKey: "opacity")
        zaOknem.set(0.2, forKey: "opacity")
        zaOknem.set("desktopOnly", forKey: "placement")

        LegacyMigration.migrateDefaults(from: macSky, to: flurry, keys: LegacyMigration.defaultsKeys, flag: "a")
        LegacyMigration.migrateDefaults(from: zaOknem, to: flurry, keys: LegacyMigration.defaultsKeys, flag: "b")
        XCTAssertEqual(flurry.double(forKey: "opacity"), 0.7, "MacSky ma pierwszeństwo")
        XCTAssertEqual(flurry.string(forKey: "placement"), "desktopOnly", "Brakujące uzupełnione ze starszej wersji")
    }
}
