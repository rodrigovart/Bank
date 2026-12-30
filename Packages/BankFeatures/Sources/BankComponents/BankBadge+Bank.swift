import BankDesignSystem

extension BankBadge {
    /// O logo do banco. Se o design system não tem o dele, as iniciais.
    public static func bank(_ institution: String) -> BankBadge {
        BankBrand(name: institution).map(BankBadge.brand) ?? .monogram(monogram(of: institution), .brandPrimary)
    }

    /// "Banco Horizonte" vira "BH", e "Itaú" vira "It".
    public static func monogram(of institution: String) -> String {
        let words = institution.split(separator: " ")
        guard words.count > 1 else { return String(institution.prefix(2)) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}
