import XCTest
@testable import Flurry

final class SmokeTests: XCTestCase {
    func testClearSkyHasNoEffect() {
        XCTAssertEqual(WeatherCondition(wmoCode: 0), .clear)
    }
}
