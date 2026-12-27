import Foundation

@MainActor
final class CreditSimulatorViewModel: ObservableObject {
    @Published var amount: Decimal = 5_000
    @Published var installments = 12
    @Published var monthlyRate: Decimal = 0.015 // 1,5% ao mês (simulação)

    var offer: CreditOffer {
        CreditOffer(amount: amount, installments: installments, monthlyRate: monthlyRate)
    }
}
