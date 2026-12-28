import BankDesignSystem
import SwiftUI

struct PixReceiptView: View {
    let receipt: PixReceipt
    let onFinish: () -> Void

    @Environment(\.themePalette) private var palette
    @State private var image: Image?

    var body: some View {
        ScrollView {
            PixReceiptCard(receipt: receipt)
                .padding(Spacing.medium)
                .padding(.top, Spacing.large)
        }
        .appBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.small) {
                if let image {
                    ShareLink(item: image, preview: SharePreview("Comprovante de Pix", image: image)) {
                        Label("Compartilhar comprovante", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                Button("Concluir", action: onFinish)
                    .buttonStyle(.primary)
            }
            .padding(Spacing.medium)
            .background(Color.appBackground)
        }
        .task { image = renderImage() }
    }

    /// O comprovante compartilhado é sempre claro, em qualquer aparência do aparelho.
    @MainActor
    private func renderImage() -> Image? {
        let renderer = ImageRenderer(
            content: PixReceiptCard(receipt: receipt)
                .frame(width: 360)
                .padding(Spacing.large)
                .background(Color.appBackground)
                .environment(\.colorScheme, .light)
                // A imagem é desenhada fora da tela e não herda a paleta.
                .themePalette(palette)
        )
        renderer.scale = 3
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}

private struct PixReceiptCard: View {
    let receipt: PixReceipt

    var body: some View {
        VStack(spacing: Spacing.medium) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(Color.income)
                .accessibilityHidden(true)
            Text("Pix enviado")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(CurrencyFormatter.string(from: receipt.transaction.amount))
                .font(.largeTitle.bold())
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Divider()

            VStack(spacing: 12) {
                DetailRow(label: "Para", value: receipt.recipient.name)
                DetailRow(label: "Instituição", value: receipt.recipient.institution)
                DetailRow(label: receipt.recipient.key.typeName, value: receipt.recipient.key.displayText)
                DetailRow(label: "Data", value: receipt.transaction.date.formatted(date: .abbreviated, time: .shortened))
                DetailRow(label: "Código", value: String(receipt.transaction.id.uuidString.prefix(8)))
            }

            Text("Transação fictícia, sem valor financeiro.")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .surfaceCard()
    }
}
