import Foundation
import os
import SwiftData

/// Cria o armazenamento SwiftData do banco.
enum BankStore {
    /// Calculado, e não guardado: `Schema` não é `Sendable` em todos os SDKs que compilam o app.
    private static var schema: Schema {
        Schema([AccountRecord.self, TransactionRecord.self, CardRecord.self, CategoryRecord.self, PlaceRuleRecord.self,
                BillRecord.self, DismissedBillRecord.self])
    }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = configuration(inMemory: inMemory)
        if !inMemory { try prepareFolder(of: configuration.url) }
        return try ModelContainer(for: schema, configurations: configuration)
    }

    static func configuration(inMemory: Bool = false) -> ModelConfiguration {
        ModelConfiguration("Bank", schema: schema, isStoredInMemoryOnly: inMemory)
    }

    static func makeContainer(url: URL) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
    }

    static func prepareFolder(of store: URL) throws {
        // Em uma instalação nova a pasta ainda não existe, e o Core Data trata isso como erro.
        let folder = store.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for error in protect(folder) {
            // Sem a proteção extra, vale a padrão do iOS. Não é motivo para esconder os dados de quem os criou.
            Logger(subsystem: "com.rodrigovart.Bank", category: "persistence")
                .error("Falha ao proteger o banco local: \(error)")
        }
    }

    /// Deixa os dados fora do backup do iCloud e do computador, e cifrados enquanto o aparelho está bloqueado.
    /// Uma falha em um arquivo não impede a proteção dos outros: todas voltam no resultado.
    ///
    /// Vale para a pasta porque o SQLite apaga e recria arquivos ao lado do banco, e os novos herdam dela.
    /// É a pasta inteira de propósito: mudar o banco para uma só dele perderia os dados de quem já usa o app.
    /// Um arquivo novo que precise de backup, ou de ser lido com o aparelho bloqueado, fica em outra pasta.
    ///
    /// Os que já existem não herdam, por isso são marcados um a um. `completeUnlessOpen`, e não `complete`,
    /// deixa terminar uma gravação que estava no meio quando o aparelho foi bloqueado.
    static func protect(_ folder: URL) -> [Error] {
        var errors: [Error] = []
        func attempt(_ change: () throws -> Void) {
            do {
                try change()
            } catch CocoaError.fileNoSuchFile, CocoaError.fileReadNoSuchFile {
                // O SQLite apagou o arquivo depois da listagem: não há o que proteger.
            } catch {
                errors.append(error)
            }
        }

        attempt {
            var folder = folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
        }
        var urls = [folder]
        attempt { urls += try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) }
        for url in urls {
            attempt {
                try FileManager.default.setAttributes(
                    [.protectionKey: FileProtectionType.completeUnlessOpen],
                    ofItemAtPath: url.path
                )
            }
        }
        return errors
    }
}
