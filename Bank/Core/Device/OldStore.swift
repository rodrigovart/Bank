import Foundation
import os

/// O banco local das versões até a 0.2.0. O app não guarda mais nada, e o que ficou no aparelho não pode sobrar.
enum OldStore {
    /// Seguro de repetir: roda a cada abertura, e uma falha tenta de novo na próxima.
    static func delete(in folder: URL = .applicationSupportDirectory) {
        // O SQLite deixa dados também nos arquivos ao lado do principal.
        for name in ["Bank.store", "Bank.store-wal", "Bank.store-shm"] {
            do {
                try FileManager.default.removeItem(at: folder.appending(path: name))
            } catch CocoaError.fileNoSuchFile {
                // Instalação nova, ou já apagado.
            } catch {
                Logger(subsystem: "com.rodrigovart.Bank", category: "device").error("O banco antigo não foi apagado: \(error)")
            }
        }
    }
}
