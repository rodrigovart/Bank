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
| Paletas | `ThemePalette`: verde, azul, roxo e laranja |
| Medidas | `Spacing` e `Radius` |
| Componentes | `PrimaryButtonStyle`, `QuickAction`, `DetailRow`, `InlineError`, `ErrorStateView` |

Para trocar a cor do app inteiro, aplique a paleta na raiz:

```swift
RootView()
    .tint(Color.brandPrimary)
    .themePalette(.blue)
```

Uma paleta nova entra como `case` em `ThemePalette`, e o compilador aponta cada cor que falta.

`ColorContrastTests` garante contraste de pelo menos 4,5:1 em todas as paletas, nos dois modos. Cor nova usada em texto entra nesse teste.
