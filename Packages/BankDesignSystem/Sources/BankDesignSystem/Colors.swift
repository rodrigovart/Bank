import SwiftUI

/// Cores do design system. Cada uma tem versão clara e escura.
public extension ShapeStyle where Self == Color {
    static var brandPrimary: Color { Color(light: 0x0B5D4B, dark: 0x3ED6A4) }
    /// Texto e ícone sobre `brandPrimary`.
    static var onBrandPrimary: Color { Color(light: 0xFFFFFF, dark: 0x06231B) }

    static var appBackground: Color { Color(light: 0xF3F7F5, dark: 0x0B1210) }
    static var surface: Color { Color(light: 0xFFFFFF, dark: 0x16211D) }
    static var textSecondary: Color { Color(light: 0x52625B, dark: 0xA3B5AD) }

    static var income: Color { Color(light: 0x0A7A4F, dark: 0x4ADE9C) }
    static var danger: Color { Color(light: 0xB3261E, dark: 0xFF9A90) }

    static var cardGradientStart: Color { Color(light: 0x0F7A62, dark: 0x0F6B57) }
    static var cardGradientEnd: Color { Color(light: 0x063A30, dark: 0x052B24) }
    static var virtualCardStart: Color { Color(light: 0x2B3A55, dark: 0x2B3A55) }
    static var virtualCardEnd: Color { Color(light: 0x121A2B, dark: 0x121A2B) }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    /// Cor sRGB no formato `0xRRGGBB`.
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
