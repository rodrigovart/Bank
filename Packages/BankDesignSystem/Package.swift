// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BankDesignSystem",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "BankDesignSystem", targets: ["BankDesignSystem"])
    ],
    targets: [
        .target(name: "BankDesignSystem"),
        .testTarget(name: "BankDesignSystemTests", dependencies: ["BankDesignSystem"])
    ]
)
