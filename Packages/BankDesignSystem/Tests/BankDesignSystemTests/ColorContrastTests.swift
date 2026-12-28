import SwiftUI
import XCTest
@testable import BankDesignSystem

/// Texto comum precisa de contraste de pelo menos 4,5:1 (WCAG AA).
final class ColorContrastTests: XCTestCase {
    func testTextColorsAreReadableInEveryPalette() {
        let pairs: [(text: Color, background: Color)] = [
            (.brandPrimary, .surface), (.brandPrimary, .appBackground), (.onBrandPrimary, .brandPrimary),
            (.textSecondary, .surface), (.textSecondary, .appBackground),
            (.income, .surface), (.danger, .surface), (.danger, .appBackground),
        ]
        for palette in ThemePalette.allCases {
            for scheme in [ColorScheme.light, .dark] {
                var environment = EnvironmentValues()
                environment.themePalette = palette
                environment.colorScheme = scheme
                let theme = "paleta \(palette), modo \(scheme)"
                for pair in pairs {
                    let ratio = contrast(luminance(pair.text, environment), luminance(pair.background, environment))
                    XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(pair.text) sobre \(pair.background), \(theme)")
                }
                for background in [Color.cardGradientStart, .cardGradientEnd, .virtualCardStart, .virtualCardEnd] {
                    XCTAssertGreaterThanOrEqual(contrast(1, luminance(background, environment)), 4.5, "Branco sobre \(background), \(theme)")
                }
            }
        }
    }

    private func contrast(_ first: Float, _ second: Float) -> Float {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private func luminance(_ color: Color, _ environment: EnvironmentValues) -> Float {
        let color = color.resolve(in: environment)
        return 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
    }
}
