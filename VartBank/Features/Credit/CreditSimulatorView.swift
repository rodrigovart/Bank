import SwiftUI

struct CreditSimulatorView: View {
    @StateObject var viewModel: CreditSimulatorViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Simulação de crédito consignado") {
                    TextField("Valor (R$)", text: $viewModel.amountText)
                        .keyboardType(.decimalPad)
                    Stepper("Parcelas: \(viewModel.installments)", value: $viewModel.installments, in: 6...48, step: 6)
                    Text("Taxa: 1,5% ao mês (simulação)")
                        .foregroundStyle(.secondary)
                }

                Section("Resultado") {
                    HStack {
                        Text("Parcela mensal")
                        Spacer()
                        Text(CurrencyFormatter.string(from: viewModel.offer.installmentValue))
                            .bold()
                    }
                    HStack {
                        Text("Valor total")
                        Spacer()
                        Text(CurrencyFormatter.string(from: viewModel.offer.totalAmount))
                    }
                }

                Text("Simulação sem compromisso. Valores fictícios, apenas para demonstração.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Crédito")
        }
    }
}
