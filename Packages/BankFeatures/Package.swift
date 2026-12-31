// swift-tools-version: 6.0
import PackageDescription

let designSystem = Target.Dependency.product(name: "BankDesignSystem", package: "Bank-DesignSystem")
let core = Target.Dependency.product(name: "BankCore", package: "BankCore")
let sample = Target.Dependency.product(name: "BankSample", package: "BankCore")
let testSupport = Target.Dependency.product(name: "BankTestSupport", package: "BankCore")

/// Um módulo para cada jornada. Nenhum depende de outro: quem liga as telas é o app.
let screens = [
    "BankHome", "BankTransactions", "BankBills", "BankBudget", "BankCategories", "BankYear", "BankBanks", "BankSettings",
]
/// Os testes de `BankSettings` ficam no app, porque passam pela conexão de verdade com o servidor.
let testedScreens = screens.filter { $0 != "BankSettings" }

let package = Package(
    name: "BankFeatures",
    platforms: [.iOS(.v17)],
    products: (["BankComponents"] + screens).map { .library(name: $0, targets: [$0]) },
    dependencies: [
        .package(path: "../BankCore"),
        // O mesmo commit do `project.yml`: com dois diferentes, o Xcode não resolve os pacotes.
        .package(
            url: "https://github.com/rodrigovart/Bank-DesignSystem",
            revision: "ef80ee4544443c3f1f133eb553a6501b1d63404d" // develop, depois da 0.7.0
        ),
    ],
    targets: [
        .target(name: "BankComponents", dependencies: [core, designSystem]),
        .testTarget(name: "BankComponentsTests", dependencies: ["BankComponents", core, designSystem]),
    ]
        + screens.map { .target(name: $0, dependencies: [core, "BankComponents", designSystem]) }
        + testedScreens.map {
            .testTarget(name: "\($0)Tests", dependencies: [.init(stringLiteral: $0), core, sample, testSupport])
        }
)
