import SwiftData
import XCTest
@testable import Bank

final class BankStoreTests: XCTestCase {
    func testProtectsTheFolderAndKeepsAnExistingStoreReadable() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = folder.appending(path: "Bank.store")
        let before = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: store))
        let sent = try await before.sendPix(to: .ana, amount: 50)

        try BankStore.protect(folder)

        let isExcluded = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
        XCTAssertEqual(isExcluded, true)
        #if !targetEnvironment(simulator)
        // O simulador não guarda a classe de proteção: isto só se confere em um aparelho.
        for path in [folder.path, store.path] {
            let protection = try FileManager.default.attributesOfItem(atPath: path)[.protectionKey] as? FileProtectionType
            XCTAssertEqual(protection, .completeUnlessOpen)
        }
        #endif

        let after = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: store))
        let transactions = try await after.fetchTransactions()
        XCTAssertEqual(transactions.first?.id, sent.id)
    }

    func testTheAppStoreStaysOutOfTheBackup() throws {
        let container = try BankStore.makeContainer()
        let store = try XCTUnwrap(container.configurations.first?.url)
        XCTAssertEqual(store.lastPathComponent, "Bank.store", "Outro caminho perderia os dados de quem já usa o app")
        let folder = store.deletingLastPathComponent()
        XCTAssertEqual(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }
}
