import SwiftUI
import XCTest
@testable import Bank

/// Texto comum precisa de contraste de pelo menos 4,5:1 (WCAG AA).
final class ColorContrastTests: XCTestCase {
    func testTextColorsAreReadableInLightAndDark() {
        let pairs: [(text: ColorResource, background: ColorResource)] = [
            (.brandPrimary, .surface), (.brandPrimary, .appBackground), (.onBrandPrimary, .brandPrimary),
            (.textSecondary, .surface), (.textSecondary, .appBackground),
            (.income, .surface), (.danger, .surface), (.danger, .appBackground),
        ]
        for style in [UIUserInterfaceStyle.light, .dark] {
            for pair in pairs {
                let ratio = contrast(luminance(pair.text, style), luminance(pair.background, style))
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(pair.text) sobre \(pair.background), modo \(style.rawValue)")
            }
            for background in [ColorResource.cardGradientStart, .cardGradientEnd, .virtualCardStart, .virtualCardEnd] {
                XCTAssertGreaterThanOrEqual(contrast(1, luminance(background, style)), 4.5, "Branco sobre \(background)")
            }
        }
    }

    private func contrast(_ first: CGFloat, _ second: CGFloat) -> CGFloat {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private func luminance(_ resource: ColorResource, _ style: UIUserInterfaceStyle) -> CGFloat {
        let color = UIColor(resource: resource).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
