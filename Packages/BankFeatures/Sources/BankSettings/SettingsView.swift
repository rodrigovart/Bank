import BankCore
import BankDesignSystem
import SwiftUI

public struct SettingsView<Categories: View>: View {
    private let connection: (any ConnectionService)?
    private let categories: () -> Categories
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green

    /// - Parameters:
    ///   - connection: `nil` com os dados de exemplo, quando não há a que se conectar.
    ///   - categories: a tela das categorias. É de outro módulo.
    public init(connection: (any ConnectionService)?, @ViewBuilder categories: @escaping () -> Categories) {
        self.connection = connection
        self.categories = categories
    }

    public var body: some View {
        Form {
            Section {
                NavigationLink { categories() } label: {
                    BankListRow("Categorias", subtitle: "Nome, ícone e limite por mês", icon: .tag)
                }
                if let connection {
                    NavigationLink { ConnectionView(service: connection) } label: {
                        BankListRow("Seus dados", subtitle: "A conexão deste iPhone com o servidor", icon: .bank)
                    }
                } else {
                    BankIconNote("O app está com dados de exemplo. O que você mudar some quando ele fechar.", icon: .empty)
                }
            }

            Section {
                ForEach(AppAppearance.allCases) { option in
                    BankOptionRow(option.title, isSelected: appearance == option) { appearance = option }
                }
            } header: {
                BankSectionTitle("Aparência")
            }

            Section {
                ForEach(ThemePalette.allCases) { option in
                    BankOptionRow(option.title, icon: .swatch, isSelected: palette == option) { palette = option }
                        // Cada opção aparece na própria cor.
                        .themePalette(option)
                }
            } header: {
                BankSectionTitle("Cor do app")
            }
        }
        .appBackground()
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension ThemePalette {
    public static let storageKey = "themePalette"

    var title: String {
        switch self {
        case .green: "Verde"
        case .blue: "Azul"
        case .purple: "Roxo"
        case .orange: "Laranja"
        }
    }
}
