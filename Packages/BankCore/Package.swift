// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BankCore",
    // O macOS entra só para os testes rodarem sem simulador.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BankCore", targets: ["BankCore"]),
        .library(name: "BankTestSupport", targets: ["BankTestSupport"]),
    ],
    targets: [
        .target(name: "BankCore"),
        // Só para testes: os exemplos e os dublês que mais de um módulo usa.
        .target(name: "BankTestSupport", dependencies: ["BankCore"]),
        .testTarget(name: "BankCoreTests", dependencies: ["BankCore"])
    ]
)
