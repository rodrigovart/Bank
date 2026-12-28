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
                    Text("Quanto você precisa?").sectionCaption()
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Parcela mensal")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                        Text(CurrencyFormatter.string(from: viewModel.offer.installmentValue))
                            .font(.largeTitle.bold())
                            .foregroundStyle(Color.brandPrimary)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    DetailRow(label: "Taxa", value: "1,5% ao mês")
                    DetailRow(label: "Total a pagar", value: CurrencyFormatter.string(from: viewModel.offer.totalAmount))
                } header: {
                    Text("Sua simulação").sectionCaption()
                } footer: {
                    Text("Crédito consignado fictício, apenas para demonstração.")
                        .sectionCaption()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .appBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Crédito")
        }
    }
}
