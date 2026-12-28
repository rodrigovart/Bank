import BankDesignSystem
import SwiftUI

/// Cobre o app quando ele vai para segundo plano: o iOS guarda uma imagem da tela para o seletor
/// de apps, e ela mostraria saldo, agência e conta a quem pegasse o aparelho.
///
/// Usa uma janela própria porque uma view na raiz ficaria embaixo das sheets, como a do Pix. E usa as
/// notificações do UIKit, em vez do `scenePhase`, porque o iOS tira a imagem logo depois delas.
@MainActor
final class PrivacyShield: NSObject {
    private(set) var cover: UIWindow?

    init(center: NotificationCenter = .default) {
        super.init()
        center.addObserver(self, selector: #selector(show), name: UIScene.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(hide), name: UIScene.willEnterForegroundNotification, object: nil)
    }

    @objc private func show(_ notification: Notification) {
        guard cover == nil, let scene = notification.object as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.rootViewController = UIHostingController(rootView: PrivacyCover())
        window.isHidden = false
        window.layoutIfNeeded()
        cover = window
    }

    @objc private func hide() {
        cover?.isHidden = true
        cover = nil
    }
}

private struct PrivacyCover: View {
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green

    var body: some View {
        ZStack {
            Color.brandPrimary.ignoresSafeArea()
            Text("Bank")
                .textRole(.title)
                .foregroundStyle(Color.onBrandPrimary)
        }
        .themePalette(palette)
    }
}

#Preview {
    PrivacyCover()
}
