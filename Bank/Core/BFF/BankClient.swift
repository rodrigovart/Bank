import BankCore
import BankNetwork
import Foundation

/// As rotas do Bank-BFF, uma função para cada. É o único lugar do app que conhece caminho e JSON.
///
/// Devolve o que o servidor manda, com os tipos de `BFF`. Quem traduz para os modelos das telas é o repositório.
/// Toda falha é um `FetchError`, com a frase pronta para a tela, ou um `CancellationError`.
struct BankClient: Sendable {
    let fetch: Fetch

    // MARK: - Pareamento

    /// Troca o código gerado no servidor pela chave deste aparelho. Ela só aparece nesta resposta.
    func pair(code: String, deviceName: String) async throws -> BFF.Pairing {
        try await fetch("/v1/devices") {
            $0.method = .post
            $0.sendsDeviceKey = false
            $0.body = BFF.PairingRequest(code: code, name: deviceName)
        }
    }

    /// O código para conectar outro aparelho. Cancela o anterior.
    func newPairingCode() async throws -> BFF.PairingCode {
        try await fetch("/v1/devices/codes") { $0.method = .post }
    }

    // MARK: - Telas

    func home() async throws -> BFF.Home {
        try await fetch("/v1/home")
    }

    func banks() async throws -> BFF.Banks {
        try await fetch("/v1/banks")
    }

    /// - Parameter month: em `AAAA-MM`.
    func statement(month: String) async throws -> BFF.Statement {
        try await fetch("/v1/statement") { $0.query = ["month": month] }
    }

    /// Procura em todos os meses. O texto vai no corpo para não ficar nos logs do servidor.
    func search(_ text: String) async throws -> BFF.SearchResult {
        try await fetch("/v1/statement/search") {
            $0.method = .post
            $0.body = BFF.SearchRequest(text: text)
        }
    }

    func transaction(id: UUID) async throws -> BFF.TransactionDetail {
        try await fetch("/v1/transactions/\(id)")
    }

    /// O que um lançamento novo ou uma conta fixa deixam escolher.
    func entryOptions() async throws -> BFF.EntryOptions {
        try await fetch("/v1/entry-options")
    }

    func categories() async throws -> BFF.Categories {
        try await fetch("/v1/categories")
    }

    func recurringBills() async throws -> BFF.RecurringBills {
        try await fetch("/v1/recurring-bills")
    }

    func budget() async throws -> BFF.Budget {
        try await fetch("/v1/budget")
    }

    func budget(categoryID: String) async throws -> BFF.CategoryBudget {
        try await fetch("/v1/budget/categories/\(categoryID)")
    }

    func year() async throws -> BFF.Year {
        try await fetch("/v1/year")
    }

    // MARK: - Mudanças

    // Quem cria escolhe o `id`: repetir o mesmo pedido depois de uma falha não grava duas vezes.

    func addCategory(id: UUID, _ category: BFF.CategoryFields) async throws {
        try await send(.post, "/v1/categories", BFF.Creation(id: id, fields: category))
    }

    func updateCategory(id: String, _ category: BFF.CategoryFields) async throws {
        try await send(.put, "/v1/categories/\(id)", category)
    }

    /// Os lançamentos e as contas fixas da categoria passam para `destinationID`.
    func deleteCategory(id: String, movingTo destinationID: String) async throws {
        try await fetch("/v1/categories/\(id)") {
            $0.method = .delete
            $0.query = ["moveTo": destinationID]
        }
    }

    func addTransaction(id: UUID, _ transaction: BFF.TransactionFields) async throws {
        try await send(.post, "/v1/transactions", BFF.Creation(id: id, fields: transaction))
    }

    func updateTransaction(id: UUID, _ choices: BFF.TransactionChoices) async throws {
        try await send(.put, "/v1/transactions/\(id)/choices", choices)
    }

    /// Só o que foi lançado à mão.
    func deleteTransaction(id: UUID) async throws {
        try await fetch("/v1/transactions/\(id)") { $0.method = .delete }
    }

    func addRecurringBill(id: UUID, _ bill: BFF.RecurringBillFields) async throws {
        try await send(.post, "/v1/recurring-bills", BFF.Creation(id: id, fields: bill))
    }

    func updateRecurringBill(id: UUID, _ bill: BFF.RecurringBillFields) async throws {
        try await send(.put, "/v1/recurring-bills/\(id)", bill)
    }

    /// Os lançamentos que a pagaram continuam no Extrato.
    func deleteRecurringBill(id: UUID) async throws {
        try await fetch("/v1/recurring-bills/\(id)") { $0.method = .delete }
    }

    /// Vale para o mês atual.
    func setRecurringBill(id: UUID, isPaid: Bool) async throws {
        try await send(.put, "/v1/recurring-bills/\(id)/payment", BFF.PaymentRequest(isPaid: isPaid))
    }

    func dismissSuggestion(name: String) async throws {
        try await send(.post, "/v1/recurring-bills/suggestion/dismissal", BFF.DismissalRequest(name: name))
    }

    private func send(_ method: HTTPMethod, _ path: String, _ body: some Encodable & Sendable) async throws {
        try await fetch(path) {
            $0.method = method
            $0.body = body
        }
    }
}
