# Guia do Figma

Regras para levar uma tela do Figma para o Bank, e do Bank para o Figma. Vale para pessoas e para ferramentas que leem o Figma pelo MCP. As regras gerais de código estão no [AGENTS.md](../AGENTS.md).

## Resumo

1. O app é SwiftUI. O React com Tailwind que o MCP do Figma devolve serve só para entender a estrutura: não traduza `div`, posição absoluta nem classe.
2. Cor, espaço, ícone, texto e botão vêm do `BankDesignSystem`. Nenhum hexadecimal ou tamanho de fonte novo em `Bank/` ou em `Packages/BankFeatures`.
3. Falta um componente, uma cor ou um ícone? Ele entra no [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem), em um PR próprio, antes da tela.
4. O desenho mostra um estado. A tela precisa de todos: carregando, vazio, erro, valores ocultos, modo escuro e a maior letra do sistema.
5. Arquivo do Figma só com valores inventados. Nunca dado real de uma pessoa.

## Do Figma para o código

1. Peça o contexto do quadro com `clientLanguages: "swift"` e `clientFrameworks: "swiftui"`, e veja também a imagem dele. Se os dois discordarem, vale a imagem.
2. Reconheça o padrão do iOS: título grande com botão é `NavigationStack` com `toolbar`, barra de baixo é `TabView`, linhas repetidas são `List` ou `BankListRow`.
3. Troque cada valor pelo token das tabelas abaixo.
4. Liste o que não tem correspondência e resolva isso no design system primeiro.
5. Escreva a View sem regra de negócio. O que calcula vai para a ViewModel.
6. Compare com a imagem nos modos claro e escuro.

## Do código para o Figma

- Use as cores da paleta verde no modo claro, que é a padrão. Outra paleta é uma variação, não um desenho novo.
- A fonte do app é a do sistema (SF Pro). O Figma pode trocá-la pela Inter, que é mais larga: um texto que quebra só no Figma não é defeito do app.
- O quadro tem 390 pt de largura.

## Tokens

Os tokens são código Swift, sem JSON nem etapa de conversão. Ficam em `Sources/BankDesignSystem/` do design system.

### Cores

Arquivo: `Colors.swift`. Cada cor tem um tom claro e um escuro, e as da marca mudam com a paleta (`ThemePalette`: verde, azul, roxo e laranja).

Os valores abaixo servem para achar o token de uma cor do Figma. Se um deles não bater com o `Colors.swift`, vale o código.

| Token | Verde claro | Verde escuro | Para quê |
|---|---|---|---|
| `brandPrimary` | `#0B5D4B` | `#3ED6A4` | Ação, ícone e destaque |
| `onBrandPrimary` | `#FFFFFF` | `#06231B` | Texto sobre `brandPrimary` |
| `brandTint` | `brandPrimary` a 12% | `brandPrimary` a 12% | Fundo suave de um ícone |
| `appBackground` | `#F3F7F5` | `#0B1210` | Fundo da tela |
| `surface` | `#FFFFFF` | `#16211D` | Fundo de um card |
| `textSecondary` | `#52625B` | `#A3B5AD` | Texto de apoio |
| `cardGradientStart` | `#0F7A62` | `#0F6B57` | Começo do degradê do saldo |
| `cardGradientEnd` | `#063A30` | `#052B24` | Fim do degradê do saldo |
| `income` | `#0A7A4F` | `#4ADE9C` | Entrada e sucesso. Igual em todas as paletas |
| `danger` | `#B3261E` | `#FF9A90` | Erro e limite passado. Igual em todas as paletas |

O texto principal usa `.primary`, do sistema. Cor nova usada em texto precisa passar no `ColorContrastTests`, com contraste de 4,5:1 em todas as paletas e nos dois modos.

### Medidas

Arquivo: `Theme.swift`.

| Token | pt | | Token | pt |
|---|---|---|---|---|
| `Spacing.xSmall` | 4 | | `Radius.control` | 14 |
| `Spacing.small` | 8 | | `Radius.card` | 20 |
| `Spacing.medium` | 16 | | | |
| `Spacing.large` | 24 | | | |

Um espaço fora da escala no desenho vai para o token mais próximo.

### Textos

Arquivos: `Components/BankText.swift` e `Components/TextRole.swift`. Todo texto simples é um `BankText("…", .papel)`, e a cor vai em `color:`. O tamanho acompanha a letra do sistema: escolha pelo papel, não pelo número.

| Papel | Fonte | Tamanho no Figma | Para quê |
|---|---|---|---|
| `.amount` | `largeTitle` negrito | 34 | Valor em destaque |
| `.title` | `title2` negrito | 22 | Topo da tela |
| `.heading` | `headline` | 17 | Seção ou card |
| `.body` | `body` | 17 | Texto comum |
| `.label` | `subheadline` médio | 15 | Nome de um item |
| `.value` | `subheadline` seminegrito | 15 | Valor de uma linha |
| `.detail` | `subheadline` | 15 | Nome acima de um valor |
| `.caption` | `footnote` | 13 | Nota no fim de um bloco |
| `.note` | `caption` médio | 12 | Texto curto junto de um desenho |

## Componentes

| No desenho | No código |
|---|---|
| Texto | `BankText("…", .papel)` |
| Card branco | `.surfaceCard()` |
| Card com título e "Ver todas" | `BankCard("…", action: BankCardAction("Ver todas") { … })` |
| Card em degradê | `.gradientCard()`, um por tela |
| Linha com ícone redondo e valor | `BankListRow`. Para uma transação, `TransactionRow` |
| Nome à esquerda, valor à direita | `BankDetailRow` |
| Nome em cima, valor grande embaixo | `BankHighlightedValue` |
| Botão cheio, com contorno ou só texto | `.buttonStyle(.primary)`, `.secondary` ou `.text` |
| Botão fixo embaixo | `.bottomBar { … }` |
| Botão só com ícone | `BankTappableIcon`, com área de toque de 44 pt |
| Atalho redondo com nome | `BankQuickAction` |
| Campo de texto | `BankInputField`. Para dinheiro, `BankAmountField` |
| Saldo em destaque | `BankBalanceCard` |
| Cartão | `BankPaymentCard` |
| Botão de ocultar valores | `BankVisibilityToggle` |
| Barra de quanto foi usado | `BankProgressBar` |
| Gráfico de barras | `BankBarChart` |
| Chave, opções lado a lado, mais e menos | `BankToggle`, `BankSegmentedPicker` e `BankStepper` |
| Lista com uma opção marcada | `BankOptionRow` |
| Folha que sobe de baixo | `.bottomSheet(isPresented:) { BankBottomSheet("…") { … } }` |
| Título de seção e linha divisória | `BankSectionTitle` e `BankDivider` |
| Etapa com botão fixo embaixo | `BankStepLayout` |
| Selo sobre uma imagem | `BankStatusTag` |
| Aviso passageiro | `.notice($notice)` |
| Carregando, vazio e erro | `skeleton()` ou `BankLoadingState`, `BankEmptyState` e `BankErrorState` |

Os componentes do design system são structs do SwiftUI que recebem dados prontos e não conhecem o app. `TransactionRow` é do app e fica no módulo `BankComponents`: só escolhe o que uma `BankListRow` mostra.

O catálogo, em `Example/` no design system, mostra cada componente em todos os estados e paletas. É o equivalente ao Storybook.

```swift
BankCard("Últimas transações", action: BankCardAction("Ver todas") { onSelectTab(.statement) }) {
    ForEach(transactions) { transaction in
        TransactionRow(transaction: transaction, isAmountHidden: hidesAmounts)
    }
}
```

## Ícones

São os Material Symbols, do Google, e não os SF Symbols. O app escolhe pelo significado em `BankIcon` (`Icons.swift`), e só esse arquivo conhece a biblioteca que os desenha.

```swift
BankIconView(.success, size: 48)
Label("Compartilhar", icon: .share)
Image(icon: .home) // Só onde o sistema exige `Image`, como na barra de abas.
```

- O nome diz para que serve: `.statement`, e não `receiptLong`.
- Ícone novo entra como `case` em `BankIcon`. Não importe o SVG do Figma para o app.
- O ícone é decorativo para o VoiceOver. Botão só com ícone usa `BankTappableIcon`, que tem nome.

O protótipo de finanças usa ícones que ainda não existem em `BankIcon`: `account_balance`, `add`, `bolt`, `calendar_month`, `category`, `check`, `checkroom`, `chevron_left`, `chevron_right`, `confirmation_number`, `devices`, `donut_small`, `event_repeat`, `house`, `inventory_2`, `payments`, `radio_button_unchecked`, `redeem`, `school`, `search` e `spa`. Os de voltar, buscar e abrir uma linha já vêm prontos do iOS.

## Imagens

- `Bank/Resources/Assets.xcassets` tem só o ícone do app e a `AccentColor`. Não há imagem nas telas nem CDN.
- `docs/images` guarda as capturas do README e não entra no app.
- Prefira desenhar com SwiftUI. Se uma imagem for indispensável, ela entra no catálogo de assets, com versão escura e nome para o VoiceOver.

## Layout

- O app é só para iPhone, em pé. Largura fixa não entra no código: use `maxWidth: .infinity` e `containerRelativeFrame`.
- Com `typeSize.isAccessibilitySize`, o que está lado a lado passa a ficar empilhado. `BankListRow`, `BankDetailRow` e `BankCard` já fazem isso.
- Medida que acompanha a letra usa `@ScaledMetric`.
- A tela usa `.appBackground()` e respeita "Reduzir movimento".

A paleta e a aparência são aplicadas uma vez, em `Bank/App/RootView.swift`:

```swift
.tint(Color.brandPrimary)
.themePalette(palette)
.preferredColorScheme(appearance.colorScheme)
```

## Onde a tela entra

A organização das pastas está no [README](../README.md), e as regras de cada camada, no [AGENTS.md](../AGENTS.md).

- Uma tela nova fica no módulo da jornada dela, em `Packages/BankFeatures`, com `NomeView.swift` e `NomeViewModel.swift`. Uma jornada nova ganha um módulo, como diz o [README](../Packages/BankFeatures/README.md) do pacote.
- O `project.yml` fixa o design system por commit. Para usar um componente novo, atualize esse commit.

## Antes de abrir o PR

- [ ] Nenhuma cor, fonte ou ícone fora do design system
- [ ] Claro, escuro e outra paleta além da verde
- [ ] Maior letra do sistema, sem texto cortado
- [ ] Carregando, vazio e erro
- [ ] "Ocultar valores" ligado, se a tela mostra dinheiro
- [ ] VoiceOver lê nome e valor juntos
- [ ] Teste de interface com `capture` na tela nova
