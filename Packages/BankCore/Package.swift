// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BankCore",
    // O macOS entra só para os testes rodarem sem simulador.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BankCore", targets: ["BankCore"]),
        .library(name: "BankSample", targets: ["BankSample"]),
        .library(name: "BankTestSupport", targets: ["BankTestSupport"]),
    ],
    targets: [
        .target(name: "BankCore"),
        // O app sem servidor: dados inventados, só na memória.
        .target(name: "BankSample", dependencies: ["BankCore"]),
        // Só para testes: os exemplos e os dublês que mais de um módulo usa.
        .target(name: "BankTestSupport", dependencies: ["BankCore", "BankSample"]),
        .testTarget(name: "BankSampleTests", dependencies: ["BankCore", "BankSample", "BankTestSupport"]),
        .testTarget(name: "BankCoreTests", dependencies: ["BankCore"])
    ]
)
