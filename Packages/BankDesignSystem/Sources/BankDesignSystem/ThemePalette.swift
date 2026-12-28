import SwiftUI

/// Paleta escolhida para o app. Aplique na raiz com `themePalette(_:)`.
public enum ThemePalette: String, CaseIterable, Identifiable, Sendable {
    case green, blue, purple, orange

    public var id: Self { self }
}

public extension View {
    /// Troca as cores de tudo o que está dentro desta view, inclusive abas, navegação e sheets.
    func themePalette(_ palette: ThemePalette) -> some View {
        environment(\.themePalette, palette)
    }
}

public extension EnvironmentValues {
    var themePalette: ThemePalette {
        get { self[ThemePaletteKey.self] }
        set { self[ThemePaletteKey.self] = newValue }
    }
}

private struct ThemePaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.green
}
