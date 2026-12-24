import Foundation

enum PixValidator {
    /// Validação simples de chave Pix: CPF (11 dígitos), e-mail,
    /// telefone (10 ou 11 dígitos) ou chave aleatória (UUID).
    static func isValid(key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if UUID(uuidString: trimmed) != nil { return true }
        if trimmed.allSatisfy(\.isNumber) {
            let digits = trimmed.count
            return digits == 10 || digits == 11
        }
        return trimmed.contains("@") && trimmed.contains(".")
    }
}
