import XCTest
@testable import Bank

final class OldStoreTests: XCTestCase {
    func testOnlyTheOldStoreIsDeleted() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: folder) }
        for name in ["Bank.store", "Bank.store-wal", "Bank.store-shm", "outro.txt"] {
            try Data([1]).write(to: folder.appending(path: name))
        }

        // Na segunda vez não há mais o que apagar.
        for _ in 0..<2 {
            OldStore.delete(in: folder)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["outro.txt"])
        }
    }
}
