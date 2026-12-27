import SwiftUI

/// Erro de uma ação, mostrado perto do que precisa ser corrigido.
struct InlineError: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(Color(.danger))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
