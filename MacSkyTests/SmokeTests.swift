import XCTest
@testable import MacSky

final class SmokeTests: XCTestCase {
    func testClearSkyHasNoEffect() {
        XCTAssertEqual(WeatherCondition(wmoCode: 0), .clear)
    }
}
