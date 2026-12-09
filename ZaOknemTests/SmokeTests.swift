import XCTest
@testable import ZaOknem

final class SmokeTests: XCTestCase {
    func testClearSkyHasNoEffect() {
        XCTAssertEqual(WeatherCondition(wmoCode: 0), .clear)
    }
}
