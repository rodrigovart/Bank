import BankDesignSystem

extension BankBadge {
    /// O logo do banco ou, sem um no design system, as iniciais. Banco que ele não conhece fica na cor do app.
    public static func bank(_ institution: String) -> BankBadge {
        let initials = monogram(of: institution)
        return BankBrand(name: institution).map { .brand($0, initials: initials) } ?? .monogram(initials, .brandPrimary)
    }

    /// "Banco Horizonte" vira "BH", e "Itaú" vira "It".
    public static func monogram(of institution: String) -> String {
        let words = institution.split(separator: " ")
        guard words.count > 1 else { return String(institution.prefix(2)) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}
