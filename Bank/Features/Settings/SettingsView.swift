import BankDesignSystem
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var container: AppContainer
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green

    var body: some View {
        Form {
            Section {
                NavigationLink { CategoriesView(viewModel: container.makeCategoriesViewModel()) } label: {
                    BankListRow("Categorias", subtitle: "Nome, ícone e limite por mês", icon: .tag)
                }
                if let connection = container.makeConnectionViewModel() {
                    NavigationLink { ConnectionView(viewModel: connection) } label: {
                        BankListRow("Seus dados", subtitle: "Conectar este iPhone ao servidor", icon: .bank)
                    }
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
    static let storageKey = "themePalette"

    var title: String {
        switch self {
        case .green: "Verde"
        case .blue: "Azul"
        case .purple: "Roxo"
        case .orange: "Laranja"
        }
    }
}

#Preview {
    NavigationStack { SettingsView() }.environmentObject(AppContainer())
}
