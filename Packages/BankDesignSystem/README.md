# BankDesignSystem

Cores, espaçamentos e componentes SwiftUI do Bank, para iOS 17+. O pacote não conhece o app: os componentes recebem dados prontos.

```swift
import BankDesignSystem

Text("Saldo")
    .foregroundStyle(.textSecondary)
    .surfaceCard()
```

| Grupo | O que tem |
|---|---|
| Cores | `brandPrimary`, `surface`, `textSecondary`, `income`, `danger` e outras, com versão clara e escura |
| Medidas | `Spacing` e `Radius` |
| Componentes | `PrimaryButtonStyle`, `QuickAction`, `DetailRow`, `InlineError`, `ErrorStateView` |

`ColorContrastTests` garante contraste de pelo menos 4,5:1 nos dois modos. Cor nova usada em texto entra nesse teste.
