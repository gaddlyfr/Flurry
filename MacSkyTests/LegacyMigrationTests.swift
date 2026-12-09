import XCTest
@testable import MacSky

final class LegacyMigrationTests: XCTestCase {
    func testCityAndSettingsAreCarriedOver() throws {
        let oldSuite = "MacSkyOld-\(UUID().uuidString)", newSuite = "MacSkyNew-\(UUID().uuidString)"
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
}
