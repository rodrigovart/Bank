import SwiftUI
import XCTest
@testable import BankDesignSystem

final class ThemePaletteTests: XCTestCase {
    func testColorsFollowThePaletteOfTheEnvironment() {
        let primaries = ThemePalette.allCases.map { palette in
            var environment = EnvironmentValues()
            environment.themePalette = palette
            return Color.brandPrimary.resolve(in: environment)
        }
        XCTAssertEqual(Set(primaries).count, ThemePalette.allCases.count)
    }

    func testGreenIsTheDefaultPalette() {
        XCTAssertEqual(EnvironmentValues().themePalette, .green)
    }
}
