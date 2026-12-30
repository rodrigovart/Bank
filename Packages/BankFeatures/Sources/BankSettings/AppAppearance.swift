import SwiftUI

/// Aparência escolhida pela pessoa. Em `system`, o app acompanha o aparelho.
public enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    public static let storageKey = "appearance"

    public var id: Self { self }

    var title: String {
        switch self {
        case .system: "Automático"
        case .light: "Claro"
        case .dark: "Escuro"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
