import Foundation
import os
import SwiftData

/// Cria o armazenamento SwiftData do banco.
enum BankStore {
    /// Calculado, e não guardado: `Schema` não é `Sendable` em todos os SDKs que compilam o app.
    private static var schema: Schema { Schema([AccountRecord.self, TransactionRecord.self, CardRecord.self]) }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration("Bank", schema: schema, isStoredInMemoryOnly: inMemory)
        if !inMemory {
            // Em uma instalação nova a pasta ainda não existe, e o Core Data trata isso como erro.
            let folder = configuration.url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            do {
                try protect(folder)
            } catch {
                // Sem a proteção extra, vale a padrão do iOS. Não é motivo para esconder os dados de quem os criou.
                Logger(subsystem: "com.rodrigovart.Bank", category: "persistence")
                    .error("Falha ao proteger o banco local: \(error)")
            }
        }
        return try ModelContainer(for: schema, configurations: configuration)
    }

    static func makeContainer(url: URL) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
    }

    /// Deixa os dados fora do backup do iCloud e do computador, e cifrados enquanto o aparelho está bloqueado.
    ///
    /// Vale para a pasta porque o SQLite apaga e recria arquivos ao lado do banco, e os novos herdam dela.
    /// Os que já existem não herdam, por isso são marcados um a um. `completeUnlessOpen`, e não `complete`,
    /// deixa terminar uma gravação que estava no meio quando o aparelho foi bloqueado.
    static func protect(_ folder: URL) throws {
        var folder = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)

        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for url in [folder] + files {
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: url.path)
        }
    }
}
