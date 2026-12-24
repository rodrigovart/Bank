import SwiftUI

/// Campo de valor em reais. O usuário digita só números e o texto
/// é formatado enquanto ele digita.
struct CurrencyField: View {
    let title: String
    @Binding var amount: Decimal
    @State private var text = ""

    init(_ title: String, amount: Binding<Decimal>) {
        self.title = title
        _amount = amount
    }

    var body: some View {
        TextField(title, text: $text, prompt: Text(CurrencyFormatter.string(from: 0)))
            .keyboardType(.numberPad)
            .onAppear { text = CurrencyInput.text(for: amount) }
            .onChange(of: text) { _, newText in
                amount = CurrencyInput.amount(from: newText)
                text = CurrencyInput.text(for: amount)
            }
            .onChange(of: amount) { _, newAmount in
                text = CurrencyInput.text(for: newAmount)
            }
    }
}
