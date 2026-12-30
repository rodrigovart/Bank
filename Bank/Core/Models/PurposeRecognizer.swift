import Foundation

/// Descobre o que não é gasto nem dinheiro novo: a fatura paga e a transferência entre contas da pessoa.
///
/// Na dúvida, o lançamento fica como comum e conta nas somas. Um gasto a mais aparece no Extrato e a pessoa corrige;
/// um gasto escondido passa despercebido.
struct PurposeRecognizer {
    /// O maior intervalo entre os dois lados do mesmo dinheiro. O pagamento da fatura demora a aparecer no cartão.
    static let longestGap: TimeInterval = 3 * day
    private static let day: TimeInterval = 86_400

    let accounts: [Account]
    let cards: [PaymentCard]

    /// Só o que foi reconhecido: quem não está no resultado é um lançamento comum.
    func purposes(of transactions: [Transaction]) -> [UUID: TransactionPurpose] {
        var purposes: [UUID: TransactionPurpose] = [:]
        let fromAccounts = transactions.filter { $0.source?.kind == .account }

        // As compras só foram contadas se o cartão está no app. Sem ele, pagar a fatura é o único gasto que aparece.
        let received = transactions.filter { $0.source?.kind == .card && isBillReceived($0) }
        received.forEach { purposes[$0.id] = .cardBill }
        let expenses = fromAccounts.filter { $0.kind == .expense }
        let paid = expenses.filter(isBillPaid)
        paid.forEach { purposes[$0.id] = .cardBill }
        // Muitos bancos dizem só "boleto" ou "pagamento": o valor igual que entrou no cartão mostra o que foi pago.
        // Quem diz casa primeiro, para o pagamento dele não apontar para outro gasto de mesmo valor.
        let matched = Set(pairs(paid, received, within: Self.longestGap) { _, _ in true }.map(\.1.id))
        let unnamed = expenses.filter { purposes[$0.id] == nil }
        for (expense, _) in pairs(unnamed, received.filter { !matched.contains($0.id) }, within: Self.longestGap, where: looksLikePayment) {
            purposes[expense.id] = .cardBill
        }

        let outgoing = expenses.filter { purposes[$0.id] == nil }
        let incoming = fromAccounts.filter { $0.kind == .income }
        // A saída que diz para onde foi casa primeiro: outro gasto de mesmo valor pode estar mais perto no tempo.
        for matches in [namesDestination, isOwnTransfer] {
            let isFree = { (transaction: Transaction) in purposes[transaction.id] == nil }
            for (expense, income) in pairs(outgoing.filter(isFree), incoming.filter(isFree), within: Self.day, where: matches) {
                purposes[expense.id] = .ownTransfer
                purposes[income.id] = .ownTransfer
            }
        }
        return purposes
    }

    // MARK: - Fatura

    /// Dinheiro que entra em um cartão é um pagamento ou um estorno. O estorno devolve uma compra e continua contando.
    private func isBillReceived(_ transaction: Transaction) -> Bool {
        let words = words(transaction.title)
        return transaction.kind == .income && !words.contains("estorno") && !Self.paymentWords.isDisjoint(with: words)
    }

    private func isBillPaid(_ transaction: Transaction) -> Bool {
        let words = words(transaction.title)
        guard words.contains("fatura") else { return false }
        if cards.contains(where: { mentions($0.institution, in: words) }) { return true }
        // Sem dizer de quem é, a fatura é do cartão do mesmo banco. "Fatura Vivo" diz que não é.
        return words.isSubset(of: Self.ownBillWords)
            && cards.contains { $0.institution == transaction.source?.institution }
    }

    /// O valor igual sozinho pode ser coincidência, e esconderia um gasto comum.
    private func looksLikePayment(_ expense: Transaction, of received: Transaction) -> Bool {
        let words = words(expense.title)
        return !Self.billWords.isDisjoint(with: words) || mentions(received.source?.institution ?? "", in: words)
    }

    private static let paymentWords: Set = ["pagamento", "pagamentos", "pagto", "pgto", "pag"]
    private static let billWords = paymentWords.union(["boleto", "fatura", "cartao"])
    private static let ownBillWords = paymentWords.union(
        ["fatura", "cartao", "credito", "de", "da", "do", "paga", "debito", "automatico"]
    )

    // MARK: - Transferência

    /// Valor igual no mesmo dia pode ser coincidência: um dos lados precisa citar o outro banco ou a própria pessoa.
    private func isOwnTransfer(_ expense: Transaction, _ income: Transaction) -> Bool {
        guard let from = expense.source, from.id != income.source?.id else { return false }
        return namesDestination(expense, income) || names(from, in: words(income.title))
    }

    private func namesDestination(_ expense: Transaction, _ income: Transaction) -> Bool {
        guard let to = income.source, to.id != expense.source?.id else { return false }
        return names(to, in: words(expense.title))
    }

    private func names(_ source: TransactionSource, in words: Set<String>) -> Bool {
        guard let account = accounts.first(where: { $0.id == source.id }) else { return false }
        let holder = self.words(account.holderName)
        return mentions(account.institution, in: words) || (holder.count > 1 && holder.isSubset(of: words))
    }

    // MARK: - Apoio

    /// Casa cada saída com a entrada de mesmo valor mais próxima no tempo. Cada lado entra em um par só.
    private func pairs(
        _ outgoing: [Transaction],
        _ incoming: [Transaction],
        within gap: TimeInterval,
        where matches: (Transaction, Transaction) -> Bool
    ) -> [(Transaction, Transaction)] {
        let incomingByAmount = Dictionary(grouping: incoming, by: \.amount)
        var candidates: [(outgoing: Transaction, incoming: Transaction, gap: TimeInterval)] = []
        for expense in outgoing {
            for income in incomingByAmount[expense.amount] ?? [] {
                let distance = abs(income.date.timeIntervalSince(expense.date))
                if distance <= gap, matches(expense, income) { candidates.append((expense, income, distance)) }
            }
        }
        var used: Set<UUID> = []
        return candidates.sorted { $0.gap < $1.gap }.compactMap { candidate in
            guard !used.contains(candidate.outgoing.id), !used.contains(candidate.incoming.id) else { return nil }
            used.formUnion([candidate.outgoing.id, candidate.incoming.id])
            return (candidate.outgoing, candidate.incoming)
        }
    }

    private func mentions(_ institution: String, in words: Set<String>) -> Bool {
        let name = self.words(institution)
        // "Banco Horizonte" costuma aparecer só como "Horizonte".
        let distinctive = name.subtracting(["banco"])
        return !name.isEmpty && (distinctive.isEmpty ? name : distinctive).isSubset(of: words)
    }

    private func words(_ text: String) -> Set<String> {
        Set(TransactionPlace.key(for: text).split { !$0.isLetter && !$0.isNumber }.map(String.init))
    }
}
