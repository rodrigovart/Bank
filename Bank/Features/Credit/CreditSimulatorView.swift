import SwiftUI

struct CreditSimulatorView: View {
    @StateObject var viewModel: CreditSimulatorViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Quanto você precisa?") {
                    CurrencyField("Valor", amount: $viewModel.amount)
                        .font(.title.bold())
                    Stepper("\(viewModel.installments) parcelas", value: $viewModel.installments, in: 6...48, step: 6)
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Parcela mensal")
                            .font(.subheadline)
                            .foregroundStyle(Color(.textSecondary))
                        Text(CurrencyFormatter.string(from: viewModel.offer.installmentValue))
                            .font(.largeTitle.bold())
                            .foregroundStyle(Color(.brandPrimary))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    LabeledContent("Taxa", value: "1,5% ao mês")
                    LabeledContent("Total a pagar", value: CurrencyFormatter.string(from: viewModel.offer.totalAmount))
                } header: {
                    Text("Sua simulação")
                } footer: {
                    Text("Crédito consignado fictício, apenas para demonstração.")
                }
            }
            .appBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Crédito")
        }
    }
}
