#if canImport(XCTest)
import XCTest
@testable import GrokBotCore

final class GrokBotCoreXCTests: XCTestCase {
    func testTwelveThemesConfigured() {
        XCTAssertEqual(AppThemeMode.allCases.count, 12)
        XCTAssertEqual(AppThemeMode.allCases.filter(\.isDark).count, 8)
        XCTAssertEqual(AppThemeMode.allCases.filter { !$0.isDark }.count, 4)
    }
}
#endif
