import BankCore
import XCTest
@testable import Bank

extension RecurringBill {
    static func sample(
        _ name: String = "Condomínio", _ amount: Decimal = 420, varies: Bool = false, day: Int = 10,
        category: TransactionCategory = .rent, source: TransactionSource? = .cash
    ) -> RecurringBill {
        RecurringBill(
            id: UUID(), name: name, amount: amount, amountVaries: varies, dueDay: day, category: category, source: source
        )
    }
}

/// Meio-dia, para o fuso da máquina não trocar o dia.
func makeDate(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
    try XCTUnwrap(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
}
