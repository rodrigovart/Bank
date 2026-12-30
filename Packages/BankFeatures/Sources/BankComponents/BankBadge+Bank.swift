import BankDesignSystem

extension BankBadge {
    /// As iniciais do banco. A cor da marca vem junto com a conexão dele: até lá, é a do app.
    public static func bank(_ institution: String) -> BankBadge {
        .monogram(monogram(of: institution), .brandPrimary)
    }

    /// "Banco Horizonte" vira "BH", e "Itaú" vira "It".
    public static func monogram(of institution: String) -> String {
        let words = institution.split(separator: " ")
        guard words.count > 1 else { return String(institution.prefix(2)) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}
