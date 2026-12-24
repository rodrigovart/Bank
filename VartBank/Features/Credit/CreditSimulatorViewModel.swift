import Foundation

@MainActor
final class CreditSimulatorViewModel: ObservableObject {
    @Published var amountText = "5000"
    @Published var installments = 12
    @Published var monthlyRate: Decimal = 0.015 // 1,5% ao mês (simulação)

    var amount: Decimal {
        Decimal(string: amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    var offer: CreditOffer {
        CreditOffer(amount: amount, installments: installments, monthlyRate: monthlyRate)
    }
}
