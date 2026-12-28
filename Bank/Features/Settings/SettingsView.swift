import BankDesignSystem
import SwiftUI

struct SettingsView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green

    var body: some View {
        Form {
            Section {
                Picker("Aparência", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Aparência").sectionCaption()
            }

            Section {
                Picker("Cor do app", selection: $palette) {
                    ForEach(ThemePalette.allCases) { option in
                        Label {
                            Text(option.title)
                        } icon: {
                            Image(systemName: "circle.fill")
                                .foregroundStyle(Color.brandPrimary)
                                .themePalette(option)
                        }
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Cor do app").sectionCaption()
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
    NavigationStack { SettingsView() }
}
