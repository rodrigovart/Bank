import Foundation

/// Cálculo de crédito com juros compostos (tabela Price):
/// parcela = P * i * (1+i)^n / ((1+i)^n - 1)
enum CreditSimulator {
    static func monthlyPayment(amount: Decimal, installments: Int, monthlyRate: Decimal) -> Decimal {
        guard installments > 0, monthlyRate > 0 else {
            return installments > 0 ? amount / Decimal(installments) : 0
        }
        let principal = NSDecimalNumber(decimal: amount).doubleValue
        let rate = NSDecimalNumber(decimal: monthlyRate).doubleValue
        let n = Double(installments)
        let factor = pow(1 + rate, n)
        let payment = principal * rate * factor / (factor - 1)
        return Decimal(payment)
    }
}
