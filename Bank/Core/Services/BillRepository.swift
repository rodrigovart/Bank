import Foundation

/// Contrato para consultar e mudar as contas fixas.
protocol BillRepository: Sendable {
    func fetchBills() async throws -> [RecurringBill]
    /// Se o gasto deste mês já está no Extrato com o mesmo nome, a conta nasce paga.
    func addBill(_ bill: RecurringBill) async throws
    func updateBill(_ bill: RecurringBill) async throws
    /// Os lançamentos que a pagaram continuam no Extrato.
    func deleteBill(id: UUID) async throws

    /// Marca a conta deste mês. Se o Extrato já tem um gasto de mesmo valor e origem, é ele o pagamento.
    /// Se não tem, lança um: o dinheiro precisa entrar nas somas. Desmarcar apaga só o que foi lançado assim.
    func setBill(id: UUID, isPaid: Bool) async throws

    /// Um gasto que se repete e ainda não é conta fixa.
    func fetchBillSuggestion() async throws -> BillSuggestion?
    /// Não pergunta de novo sobre este nome.
    func dismissBillSuggestion(name: String) async throws

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
