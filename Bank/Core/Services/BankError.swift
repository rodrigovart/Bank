import Foundation

enum BankError: LocalizedError {
    case insufficientFunds
    case invalidPixKey
    case invalidAmount
    case unavailable
    case cardNotFound
    case transactionNotFound
    case emptyTransactionTitle
    case longTransactionTitle
    case requiredTransaction
    case sourceNotFound
    case incomeOnCard
    case futureTransaction
    case categoryNotFound
    case emptyCategoryName
    case longCategoryName
    case duplicateCategoryName
    case requiredCategory
    case billNotFound
    case billPaidByName
    case emptyBillName
    case duplicateBillName
    case invalidDueDay

    var errorDescription: String? {
        switch self {
        case .insufficientFunds: return "Saldo insuficiente para essa transferência."
        case .invalidPixKey: return "Chave Pix inválida. Confira o CPF, celular, e-mail ou chave aleatória."
        case .invalidAmount: return "Informe um valor maior que zero."
        case .unavailable: return "Não foi possível carregar seus dados. Tente novamente."
        case .cardNotFound: return "Não encontramos esse cartão."
        case .transactionNotFound: return "Esse lançamento não existe mais."
        case .emptyTransactionTitle: return "Dê um nome para o lançamento."
        case .longTransactionTitle: return "Use um nome com até \(NewTransaction.maximumTitleLength) letras."
        case .requiredTransaction: return "Só dá para apagar o que você lançou à mão."
        case .sourceNotFound: return "Essa conta não está mais no app."
        case .incomeOnCard: return "Em um cartão não entra dinheiro. Escolha uma conta ou o dinheiro vivo."
        case .futureTransaction: return "Escolha hoje ou um dia que já passou."
        case .categoryNotFound: return "Essa categoria não existe mais."
        case .emptyCategoryName: return "Dê um nome para a categoria."
        case .longCategoryName: return "Use um nome com até \(TransactionCategory.maximumNameLength) letras."
        case .duplicateCategoryName: return "Já existe uma categoria com esse nome."
        case .requiredCategory: return "Essa categoria não pode ser apagada."
        case .billNotFound: return "Essa conta fixa não existe mais."
        case .billPaidByName: return "O Extrato tem um lançamento com o nome desta conta. É ele que a marca como paga."
        case .emptyBillName: return "Dê um nome para a conta fixa."
        case .duplicateBillName: return "Já existe uma conta fixa com esse nome."
        case .invalidDueDay: return "Escolha um dia de 1 a 31."
        }
    }
}
