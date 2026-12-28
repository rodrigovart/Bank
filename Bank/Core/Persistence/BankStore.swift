import Foundation
import SwiftData

/// Cria o armazenamento SwiftData do banco.
enum BankStore {
    /// Calculado, e não guardado: `Schema` não é `Sendable` em todos os SDKs que compilam o app.
    private static var schema: Schema { Schema([AccountRecord.self, TransactionRecord.self, CardRecord.self]) }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        // Em uma instalação nova a pasta ainda não existe, e o Core Data trata isso como erro.
        try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        return try ModelContainer(
            for: schema,
            configurations: ModelConfiguration("Bank", schema: schema, isStoredInMemoryOnly: inMemory)
        )
    }

    static func makeContainer(url: URL) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
    }
}
