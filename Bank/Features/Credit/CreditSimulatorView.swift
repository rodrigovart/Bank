import BankDesignSystem
import SwiftUI

struct CreditSimulatorView: View {
    @StateObject var viewModel: CreditSimulatorViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CurrencyField("Valor", amount: $viewModel.amount, textStyle: .title1)
                    Stepper("\(viewModel.installments) parcelas", value: $viewModel.installments, in: 6...48, step: 6)
                } header: {
                    BankSectionTitle("Quanto você precisa?")
                }

                Section {
                    BankHighlightedValue(
                        label: "Parcela mensal",
                        value: CurrencyFormatter.string(from: viewModel.offer.installmentValue)
                    )
                    .foregroundStyle(Color.brandPrimary)
                    BankDetailRow(label: "Taxa", value: "1,5% ao mês")
                    BankDetailRow(label: "Total a pagar", value: CurrencyFormatter.string(from: viewModel.offer.totalAmount))
                } header: {
                    BankSectionTitle("Sua simulação")
                } footer: {
                    BankSectionTitle("Crédito consignado fictício, apenas para demonstração.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .appBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Crédito")
        }
    }
}
