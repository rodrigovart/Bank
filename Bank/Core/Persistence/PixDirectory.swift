import Foundation

/// Consulta de chaves simulada. A mesma chave sempre leva à mesma pessoa fictícia.
enum PixDirectory {
    private static let people = [
        ("Ana Martins", "Banco Aurora"),
        ("Bruno Carvalho", "Banco Horizonte"),
        ("Carla Nogueira", "Cooperativa Ipê"),
        ("Diego Fontes", "Banco Aurora"),
        ("Elisa Prado", "Banco Maré"),
    ]

    static func recipient(for key: PixKey) -> PixRecipient {
        let (name, institution) = people[index(for: key)]
        return PixRecipient(name: name, institution: institution, key: key)
    }

    private static func index(for key: PixKey) -> Int {
        if case .email(let address) = key,
           let match = people.firstIndex(where: { address.hasPrefix($0.0.prefix { $0 != " " }.lowercased()) }) {
            return match
        }
        // `hashValue` muda a cada execução; a soma dos bytes não.
        return key.displayText.utf8.reduce(0) { $0 + Int($1) } % people.count
    }
}
