import BankCore
import Foundation

/// Gera o código que conecta outro aparelho. Cada um pede o Face ID.
@MainActor
final class PairingCodeViewModel: ObservableObject {
    @Published private(set) var code: PairingCode?
    @Published private(set) var isWorking = false

    private let service: any ConnectionService
    /// Muda a cada `forget()`: um código que chega depois de a pessoa sair não pode aparecer.
    private var generation = 0

    init(service: any ConnectionService) {
        self.service = service
    }

    /// Devolve a frase do erro, se houver.
    func generate() async -> String? {
        // Um toque duplo cancelaria o código que acabou de aparecer.
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        let generation = generation
        do {
            let new = try await service.newCode()
            if generation == self.generation { code = new }
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            return generation == self.generation ? error.localizedDescription : nil
        }
    }

    /// Quem pega o iPhone depois não encontra o código na tela.
    func forget() {
        generation += 1
        code = nil
    }
}

extension PairingCode {
    /// "Vale por 9:58 e só uma vez".
    func validityText(at now: Date) -> String {
        let seconds = Int(expiresAt.timeIntervalSince(now).rounded(.down))
        guard seconds > 0 else { return "Este código venceu. Gere outro." }
        return "Vale por \(seconds / 60):\(String(format: "%02d", seconds % 60)) e só uma vez"
    }
}
