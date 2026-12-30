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
        .bottomBar {
            if let image {
                ShareLink(item: image, preview: SharePreview("Comprovante de Pix", image: image)) {
                    Label("Compartilhar comprovante", icon: .share)
                }
                .buttonStyle(.secondary)
            }
            Button("Concluir", action: onFinish)
                .buttonStyle(.primary)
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
            BankOutcomeMark(.success)
            BankText("Pix enviado", .heading)
            BankText(CurrencyFormatter.string(from: receipt.transaction.amount), .amount)

            BankDivider()

            VStack(spacing: 12) {
                BankDetailRow(label: "Para", value: receipt.recipient.name)
                BankDetailRow(label: "Instituição", value: receipt.recipient.institution)
                BankDetailRow(label: receipt.recipient.key.typeName, value: receipt.recipient.key.displayText)
                BankDetailRow(label: "Data", value: receipt.transaction.date.formatted(date: .abbreviated, time: .shortened))
                BankDetailRow(label: "Código", value: String(receipt.transaction.id.uuidString.prefix(8)))
            }

            BankText("Transação fictícia, sem valor financeiro.", .caption)
        }
        .surfaceCard()
    }
}
