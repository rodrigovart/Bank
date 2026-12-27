import SwiftUI
import UIKit

/// Campo de valor em reais. O usuário digita só números, que entram pela
/// direita como centavos.
///
/// Usa `UITextField` porque o `TextField` do SwiftUI aplica a formatação
/// depois da digitação, e dígitos digitados rápido se perdem no caminho.
struct CurrencyField: UIViewRepresentable {
    let title: String
    @Binding var amount: Decimal
    var textStyle: UIFont.TextStyle = .body
    var focusesOnAppear = false

    init(
        _ title: String,
        amount: Binding<Decimal>,
        textStyle: UIFont.TextStyle = .body,
        focusesOnAppear: Bool = false
    ) {
        self.title = title
        _amount = amount
        self.textStyle = textStyle
        self.focusesOnAppear = focusesOnAppear
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(amount: $amount)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = EndCaretTextField()
        field.focusesOnAppear = focusesOnAppear
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.placeholder = CurrencyFormatter.string(from: 0)
        field.accessibilityLabel = title
        field.adjustsFontForContentSizeCategory = true
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 17
        field.font = UIFontMetrics(forTextStyle: textStyle).scaledFont(for: boldFont)
        field.setContentHuggingPriority(.required, for: .vertical)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.amount = $amount
        let text = CurrencyInput.text(for: amount)
        if field.text != text { field.text = text }
    }

    private var boldFont: UIFont {
        let defaultSize = UITraitCollection(preferredContentSizeCategory: .large)
        let size = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: defaultSize).pointSize
        return .systemFont(ofSize: size, weight: .bold)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var amount: Binding<Decimal>

        init(amount: Binding<Decimal>) {
            self.amount = amount
        }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString: String) -> Bool {
            // O texto do campo é a referência: ele já inclui a tecla anterior,
            // mesmo que o SwiftUI ainda não tenha redesenhado a tela.
            let current = field.text ?? ""
            let newAmount = CurrencyInput.amount(
                editing: current,
                with: replacementString,
                replacesAll: range.length > 0 && range.length == (current as NSString).length
            )
            field.text = CurrencyInput.text(for: newAmount)
            amount.wrappedValue = newAmount
            return false
        }
    }
}

/// Mantém o cursor no fim, já que os dígitos sempre entram pela direita.
private final class EndCaretTextField: UITextField {
    var focusesOnAppear = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard focusesOnAppear, window != nil else { return }
        focusesOnAppear = false
        becomeFirstResponder()
    }

    override func closestPosition(to point: CGPoint) -> UITextPosition? {
        endOfDocument
    }
}

#Preview {
    CurrencyField("Valor", amount: .constant(1234.56), textStyle: .largeTitle).padding()
}
