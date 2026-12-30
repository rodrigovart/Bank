import Foundation

extension JSONDecoder {
    /// Lê as respostas do BFF. Um `Date` é um instante, como `2026-12-29T09:00:00.000Z`.
    /// Dia (`2026-12-29`) e mês (`2026-12`) não têm hora nem fuso: leia como texto.
    static var bank: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            // O formato do sistema aceita com ou sem fração de segundo, nunca os dois.
            for hasFraction in [true, false] {
                let style = Date.ISO8601FormatStyle(includingFractionalSeconds: hasFraction)
                if let date = try? style.parse(text) { return date }
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Não é um instante.")
        }
        return decoder
    }
}

extension DecodingError {
    /// Onde a leitura falhou. A descrição do sistema não serve: ela pode citar o valor, que é um dado da pessoa.
    var path: String? {
        let keys: [any CodingKey]
        switch self {
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            keys = context.codingPath
        case .keyNotFound(let key, let context):
            keys = context.codingPath + [key]
        @unknown default:
            return nil
        }
        return keys.isEmpty ? nil : keys.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
    }
}
