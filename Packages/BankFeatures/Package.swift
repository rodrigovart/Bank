// swift-tools-version: 6.0
import PackageDescription

let designSystem = Target.Dependency.product(name: "BankDesignSystem", package: "Bank-DesignSystem")
let core = Target.Dependency.product(name: "BankCore", package: "BankCore")
let testSupport = Target.Dependency.product(name: "BankTestSupport", package: "BankCore")

let package = Package(
    name: "BankFeatures",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "BankComponents", targets: ["BankComponents"]),
        .library(name: "BankBills", targets: ["BankBills"]),
    ],
    dependencies: [
        .package(path: "../BankCore"),
        // O mesmo commit do `project.yml`: com dois diferentes, o Xcode não resolve os pacotes.
        .package(
            url: "https://github.com/rodrigovart/Bank-DesignSystem",
            revision: "0a9ac8abcd874f41f18abd4d18709498b57afc08" // 0.7.0
        ),
    ],
    targets: [
        .target(name: "BankComponents", dependencies: [core, designSystem]),
        .target(name: "BankBills", dependencies: [core, "BankComponents", designSystem]),
        .testTarget(name: "BankBillsTests", dependencies: ["BankBills", core, testSupport]),
    ]
)
