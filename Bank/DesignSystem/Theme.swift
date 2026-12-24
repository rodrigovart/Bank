import SwiftUI

// As cores ficam em `Assets.xcassets`, com versão clara e escura,
// e são usadas pelo nome gerado: `Color(.brandPrimary)`.

enum Spacing {
    static let small: CGFloat = 8
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
}

enum Radius {
    static let control: CGFloat = 14
    static let card: CGFloat = 20
}

extension View {
    /// Cabeçalhos e rodapés de `Form` e `List`: o cinza do sistema tem pouco contraste neste fundo.
    func sectionCaption() -> some View {
        foregroundStyle(Color(.textSecondary))
            .textCase(nil)
            // O `List` pode reservar uma linha só para o título: melhor encolher do que cortar.
            .minimumScaleFactor(0.7)
    }

    /// Bloco de conteúdo sobre o fundo do app.
    func surfaceCard() -> some View {
        padding(Spacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.surface), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    /// Fundo padrão das telas, inclusive das que usam `List` ou `Form`.
    func appBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color(.appBackground))
    }
}
