import SwiftData
import XCTest
@testable import Bank

final class BankStoreTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testCreatesAndProtectsTheFolderOfANewInstall() throws {
        try BankStore.prepareFolder(of: folder.appending(path: "Bank.store"))
        XCTAssertTrue(try isExcludedFromBackup(folder))
    }

    func testProtectsAnExistingStoreAndKeepsItReadable() async throws {
        let store = folder.appending(path: "Bank.store")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let before = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: store))
        try await before.addTransaction(.sample())
        let saved = try await before.fetchTransactions()

        try BankStore.prepareFolder(of: store)

        XCTAssertTrue(try isExcludedFromBackup(folder))
        #if !targetEnvironment(simulator)
        // O simulador não guarda a classe de proteção: isto só se confere em um aparelho.
        for path in [folder.path, store.path] {
            let protection = try FileManager.default.attributesOfItem(atPath: path)[.protectionKey] as? FileProtectionType
            XCTAssertEqual(protection, .completeUnlessOpen)
        }
        #endif

        let after = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: store))
        let transactions = try await after.fetchTransactions()
        XCTAssertEqual(transactions, saved)
    }

    func testAFileThatVanishesDoesNotCountAsAFailure() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Um link para um arquivo que não existe aparece na listagem e some na hora de proteger.
        try FileManager.default.createSymbolicLink(
            at: folder.appending(path: "Bank.store-wal"),
            withDestinationURL: folder.appending(path: "apagado")
        )
        XCTAssertTrue(BankStore.protect(folder).isEmpty)
    }

    func testReportsWhatCouldNotBeProtected() {
        XCTAssertFalse(BankStore.protect(URL(filePath: "/System")).isEmpty)
    }

    func testTheStoreKeepsItsPath() {
        XCTAssertEqual(
            BankStore.configuration().url.standardizedFileURL,
            URL.applicationSupportDirectory.appending(path: "Bank.store").standardizedFileURL,
            "Outro caminho perderia os dados de quem já usa o app"
        )
    }

    private func isExcludedFromBackup(_ url: URL) throws -> Bool {
        try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup ?? false
    }
}
