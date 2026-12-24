import Foundation

/// Chave Pix já validada. Se existe um `PixKey`, o formato dele está certo.
enum PixKey: Hashable, Sendable {
    case cpf(String)
    case phone(String)
    case email(String)
    case random(UUID)

    init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if let uuid = UUID(uuidString: trimmed) {
            self = .random(uuid)
        } else if trimmed.contains("@") {
            guard trimmed.wholeMatch(of: /[^\s@]+@[^\s@.]+(\.[^\s@.]+)+/) != nil else { return nil }
            self = .email(trimmed.lowercased())
        } else {
            guard let number = Self.number(from: trimmed) else { return nil }
            self = number
        }
    }

    var typeName: String {
        switch self {
        case .cpf: return "CPF"
        case .phone: return "Celular"
        case .email: return "E-mail"
        case .random: return "Chave aleatória"
        }
    }

    /// Texto para mostrar na tela. O CPF aparece parcialmente oculto.
    var displayText: String {
        switch self {
        case .cpf(let digits):
            let middle = digits.dropFirst(3).dropLast(2)
            return "***.\(middle.prefix(3)).\(middle.suffix(3))-**"
        case .phone(let digits):
            return "(\(digits.prefix(2))) \(digits.dropFirst(2).prefix(5))-\(digits.suffix(4))"
        case .email(let address):
            return address
        case .random(let uuid):
            return uuid.uuidString.lowercased()
        }
    }

    private static func number(from text: String) -> PixKey? {
        guard text.allSatisfy({ "0123456789.-() +".contains($0) }) else { return nil }
        var digits = text.filter { ("0"..."9").contains($0) }

        if digits.count == 13, digits.hasPrefix("55") {
            digits.removeFirst(2)
            return isMobile(digits) ? .phone(digits) : nil
        }
        // Alguns números servem como CPF e como celular. O CPF vem primeiro
        // porque tem dígitos verificadores; com +55, vale sempre o celular.
        if isCPF(digits) { return .cpf(digits) }
        return isMobile(digits) ? .phone(digits) : nil
    }

    private static func isMobile(_ digits: String) -> Bool {
        digits.wholeMatch(of: /[1-9][1-9]9[0-9]{8}/) != nil
    }

    private static func isCPF(_ text: String) -> Bool {
        let digits = text.compactMap(\.wholeNumberValue)
        guard digits.count == 11, Set(digits).count > 1 else { return false }

        return [9, 10].allSatisfy { count in
            let sum = digits.prefix(count).enumerated().reduce(0) { $0 + $1.element * (count + 1 - $1.offset) }
            let remainder = sum * 10 % 11
            return digits[count] == (remainder == 10 ? 0 : remainder)
        }
    }
}
