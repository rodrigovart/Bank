import XCTest
@testable import Bank

final class PurposeRecognizerTests: XCTestCase {
    private let bank = PurposeRecognizerTests.account("Bank")
    private let horizonte = PurposeRecognizerTests.account("Banco Horizonte")
    private let card = PaymentCard(
        id: UUID(), institution: "Bank", type: .physical, lastDigits: "0000", holderName: "ANA LIMA",
        invoiceAmount: 0, availableLimit: 0, isBlocked: false
    )
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    // MARK: - Fatura

    func testABillOfAKnownCardIsNotSpending() {
        let titles = ["Pagamento da fatura", "PAGTO FATURA CARTÃO DE CRÉDITO", "Fatura Bank final 0000"]
        for title in titles {
            XCTAssertEqual(purposes([make(title, 100, .expense, bank.source)]), [.cardBill], title)
        }
        XCTAssertEqual(purposes([make("Fatura Bank paga", 100, .expense, horizonte.source)]), [.cardBill], "Paga por outro banco")
    }

    /// Sem o cartão no app, as compras dele não apareceram em lugar nenhum: o pagamento é o gasto.
    func testABillOfAnUnknownCardStillCounts() {
        XCTAssertEqual(purposes([make("Pagamento da fatura", 100, .expense, horizonte.source)]), [nil])
        XCTAssertEqual(purposes([make("Fatura Outro Cartão", 100, .expense, bank.source)]), [nil])
        XCTAssertEqual(purposes([make("Fatura Vivo", 100, .expense, bank.source)]), [nil], "Conta de telefone")
        XCTAssertEqual(purposes([make("Pagamento da fatura", 100, .expense, bank.source)], cards: []), [nil])
    }

    func testThePaymentReceivedByTheCardRevealsTheExpense() {
        XCTAssertEqual(purposes([
            make("Boleto 0231", 100, .expense, horizonte.source),
            make("Pagamento recebido", 100, .income, card.source, days: 3),
        ]), [.cardBill, .cardBill])
        XCTAssertEqual(purposes([
            make("Débito Bank", 100, .expense, horizonte.source),
            make("Pagamento recebido", 100, .income, card.source),
        ]), [.cardBill, .cardBill], "Cita o banco do cartão")
        XCTAssertEqual(purposes([
            make("Boleto 0231", 100, .expense, horizonte.source),
            make("Pagamento recebido", 100, .income, card.source, days: 4),
        ]), [nil, .cardBill], "Longe demais para ser o mesmo dinheiro")
    }

    func testTheSameAmountAsAPaymentAloneIsACoincidence() {
        XCTAssertEqual(purposes([
            make("Assinatura de streaming", 100, .expense, horizonte.source),
            make("Pagamento recebido", 100, .income, card.source, days: 1),
        ]), [nil, .cardBill])
    }

    func testThePaymentReceivedPointsToOneExpenseOnly() {
        XCTAssertEqual(purposes([
            make("Pagamento da fatura", 100, .expense, bank.source),
            make("Boleto da escola", 100, .expense, bank.source, days: 2),
            make("Pagamento recebido", 100, .income, card.source, days: 2),
        ]), [.cardBill, nil, .cardBill])
    }

    /// O estorno devolve uma compra que contou como gasto.
    func testARefundOnTheCardStillCounts() {
        XCTAssertEqual(purposes([
            make("Loja", 100, .income, card.source),
            make("Estorno de pagamento", 100, .income, card.source),
        ]), [nil, nil])
    }

    // MARK: - Transferência

    func testMoneyBetweenOwnAccountsIsNotSpendingNorIncome() {
        let pairs = [
            ("Transferência para o Banco Horizonte", "Transferência recebida"),
            ("TED HORIZONTE", "TED"),
            ("Pix enviado", "Pix recebido — Bank"),
            ("Pix enviado ANA LIMA", "Pix recebido"),
        ]
        for (sent, received) in pairs {
            XCTAssertEqual(purposes([
                make(sent, 100, .expense, bank.source),
                make(received, 100, .income, horizonte.source),
            ]), [.ownTransfer, .ownTransfer], sent)
        }
    }

    func testTheSameAmountAloneIsACoincidence() {
        XCTAssertEqual(purposes([
            make("Pix enviado — Bruno", 100, .expense, bank.source),
            make("Pix recebido — Carla", 100, .income, horizonte.source),
        ]), [nil, nil])
    }

    func testATransferNeedsBothSides() {
        let sent = make("Transferência para o Banco Horizonte", 100, .expense, bank.source)
        XCTAssertEqual(purposes([sent]), [nil])
        XCTAssertEqual(purposes([sent, make("TED", 99, .income, horizonte.source)]), [nil, nil], "Outro valor")
        XCTAssertEqual(purposes([sent, make("TED", 100, .income, horizonte.source, days: 2)]), [nil, nil], "Outro dia")
        XCTAssertEqual(purposes([sent, make("TED Bank", 100, .income, bank.source)]), [nil, nil], "A mesma conta")
    }

    func testEachSideEntersOnePairAndTheClosestWins() {
        XCTAssertEqual(purposes([
            make("Pix para Horizonte", 100, .expense, bank.source),
            make("Pix para Horizonte", 100, .expense, bank.source, days: 0.5),
            make("Pix recebido", 100, .income, horizonte.source, days: 0.6),
        ]), [nil, .ownTransfer, .ownTransfer])
    }

    /// "TED Bank" casaria com qualquer gasto do Bank de mesmo valor, e o presente sairia das somas.
    func testTheExpenseThatNamesTheOtherBankWinsOverACloserOne() {
        XCTAssertEqual(purposes([
            make("Transferência para o Banco Horizonte", 100, .expense, bank.source),
            make("TED Bank", 100, .income, horizonte.source, days: 0.5),
            make("Presente", 100, .expense, bank.source, days: 0.5),
        ]), [.ownTransfer, .ownTransfer, nil])
    }

    // MARK: - Apoio

    private static func account(_ institution: String) -> Account {
        Account(id: UUID(), institution: institution, holderName: "Ana Lima", agency: "", number: "", balance: 0, creditLimit: 0)
    }

    private func make(_ title: String, _ amount: Decimal, _ kind: TransactionKind, _ source: TransactionSource, days: Double = 0) -> Transaction {
        Transaction(
            id: UUID(), title: title, category: .other, amount: amount, kind: kind,
            date: start.addingTimeInterval(days * 86_400), source: source
        )
    }

    private func purposes(_ transactions: [Transaction], cards: [PaymentCard]? = nil) -> [TransactionPurpose?] {
        let recognizer = PurposeRecognizer(accounts: [bank, horizonte], cards: cards ?? [card])
        let found = recognizer.purposes(of: transactions)
        return transactions.map { found[$0.id] }
    }
}
