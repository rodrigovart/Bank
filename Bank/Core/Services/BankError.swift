import Foundation

enum BankError: LocalizedError {
    case insufficientFunds
    case invalidPixKey
    case invalidAmount
    case unavailable

    var errorDescription: String? {
        switch self {
        case .insufficientFunds: return "Saldo insuficiente para essa transferência."
        case .invalidPixKey: return "Chave Pix inválida. Confira o CPF, celular, e-mail ou chave aleatória."
        case .invalidAmount: return "Informe um valor maior que zero."
        case .unavailable: return "Não foi possível carregar seus dados. Tente novamente."
        }
    }
}
