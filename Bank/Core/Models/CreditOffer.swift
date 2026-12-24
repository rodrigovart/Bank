import Foundation

/// Simulação de crédito consignado: o valor é calculado no ViewModel
/// a partir de `amount`, `installments` e `monthlyRate`.
struct CreditOffer: Equatable {
    let amount: Decimal
    let installments: Int
    let monthlyRate: Decimal

    var installmentValue: Decimal {
        CreditSimulator.monthlyPayment(amount: amount, installments: installments, monthlyRate: monthlyRate)
    }

    var totalAmount: Decimal {
        installmentValue * Decimal(installments)
    }
}
