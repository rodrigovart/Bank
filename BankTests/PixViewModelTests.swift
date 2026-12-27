import XCTest
@testable import Bank

@MainActor
final class PixViewModelTests: XCTestCase {
    private let repository = BankRepositoryStub()
    private let authenticator = AuthenticatorStub()

    private func makeViewModel() -> PixViewModel {
        PixViewModel(repository: repository, authenticator: authenticator)
    }

    private func makeViewModelAtReview(amount: Decimal = 40) async -> PixViewModel {
        let viewModel = makeViewModel()
        viewModel.keyText = "ana@email.com"
        await viewModel.confirmKey()
        viewModel.amount = amount
        viewModel.confirmAmount()
        return viewModel
    }

    func testInvalidKeyShowsErrorAndStays() async {
        let viewModel = makeViewModel()
        viewModel.keyText = "abc"
        await viewModel.confirmKey()
        XCTAssertEqual(viewModel.errorMessage, BankError.invalidPixKey.errorDescription)
        XCTAssertEqual(viewModel.path, [])

        viewModel.keyText = "ana@email.com"
        XCTAssertNil(viewModel.errorMessage, "Corrigir a chave limpa o erro")
    }

    func testValidKeyLoadsRecipientAndBalance() async {
        let viewModel = makeViewModel()
        viewModel.keyText = "ana@email.com"
        await viewModel.confirmKey()
        XCTAssertEqual(viewModel.recipient?.key, .email("ana@email.com"))
        XCTAssertEqual(viewModel.balance, repository.account.balance)
        XCTAssertEqual(viewModel.path, [.amount])
    }

    func testResponseForAnEditedKeyIsIgnored() async throws {
        let viewModel = makeViewModel()
        viewModel.keyText = "ana@email.com"
        repository.holdsFetches = true
        let search = Task { await viewModel.confirmKey() }
        try await waitUntil { repository.heldFetchCount == 1 }

        viewModel.keyText = "bia@email.com"
        repository.releaseFetch()
        await search.value

        XCTAssertNil(viewModel.recipient)
        XCTAssertEqual(viewModel.path, [])
        XCTAssertFalse(viewModel.isWorking)
    }

    func testAmountAboveBalanceDoesNotReachReview() async {
        let viewModel = await makeViewModelAtReview(amount: 100.01)
        XCTAssertEqual(viewModel.errorMessage, BankError.insufficientFunds.errorDescription)
        XCTAssertEqual(viewModel.path, [.amount])
    }

    func testTransferProducesReceipt() async {
        let viewModel = await makeViewModelAtReview()
        await viewModel.confirmTransfer()
        XCTAssertEqual(viewModel.receipt?.transaction.amount, 40)
        XCTAssertEqual(repository.sentPixCount, 1)
    }

    func testNothingIsSentWithoutAuthentication() async {
        authenticator.error = AuthenticationError.failed
        let viewModel = await makeViewModelAtReview()
        await viewModel.confirmTransfer()
        XCTAssertEqual(repository.sentPixCount, 0)
        XCTAssertNil(viewModel.receipt)
        XCTAssertEqual(viewModel.errorMessage, AuthenticationError.failed.errorDescription)
    }

    func testCancellingAuthenticationShowsNoError() async {
        authenticator.error = AuthenticationError.cancelled
        let viewModel = await makeViewModelAtReview()
        await viewModel.confirmTransfer()
        XCTAssertEqual(repository.sentPixCount, 0)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.path, [.amount, .review])
    }

    func testCancellingTheTaskShowsNoError() async throws {
        authenticator.delay = .seconds(5)
        let viewModel = await makeViewModelAtReview()
        let transfer = Task { await viewModel.confirmTransfer() }
        try await waitUntil { viewModel.isWorking }
        transfer.cancel()
        await transfer.value

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(repository.sentPixCount, 0)
        XCTAssertFalse(viewModel.isWorking)
    }

    func testSendsTheAuthenticatedAmountEvenIfItChangesMeanwhile() async {
        let viewModel = await makeViewModelAtReview(amount: 40)
        authenticator.onAuthenticate = { [weak viewModel] in viewModel?.amount = 90 }
        await viewModel.confirmTransfer()
        XCTAssertEqual(viewModel.amount, 90, "O valor precisa mudar durante a autenticação")
        XCTAssertEqual(viewModel.receipt?.transaction.amount, 40)
    }

    func testDoubleTapSendsOnlyOnePix() async {
        authenticator.delay = .milliseconds(50)
        let viewModel = await makeViewModelAtReview()
        async let first: Void = viewModel.confirmTransfer()
        async let second: Void = viewModel.confirmTransfer()
        _ = await (first, second)
        await viewModel.confirmTransfer()
        XCTAssertEqual(repository.sentPixCount, 1)
    }
}
