// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BankNetwork",
    // O macOS entra só para os testes rodarem sem simulador.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BankNetwork", targets: ["BankNetwork"])
    ],
    targets: [
        .target(name: "BankNetwork"),
        .testTarget(name: "BankNetworkTests", dependencies: ["BankNetwork"])
    ]
)
