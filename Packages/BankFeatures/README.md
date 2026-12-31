# BankFeatures

As telas do Bank, um módulo para cada jornada. Cada um compila e é testado sem o app, e nenhum conhece outro.

| Módulo | Entrada | O que tem |
|---|---|---|
| `BankHome` | `HomeView` | O mês: saldo, gastos, bancos e próximas faturas |
| `BankTransactions` | `StatementView`, `NewTransactionView` | O Extrato, a busca, o detalhe e o lançamento à mão |
| `BankBills` | `BillsView` | Contas fixas: a lista do mês, a sugestão e o editor |
| `BankBudget` | `BudgetView` | O orçamento do mês e os gastos de uma categoria |
| `BankCategories` | `CategoriesView` | As categorias e o limite de cada uma |
| `BankYear` | `YearView` | Os últimos 12 meses |
| `BankBanks` | `BanksView` | Contas, cartões e faturas de cada banco |
| `BankSettings` | `SettingsView`, `ConnectionView` | Aparência, cor, a conexão com o servidor e o código para conectar outro aparelho |
| `BankComponents` | | O que mais de uma tela mostra: `TransactionRow`, `SpendingView` e os ícones das categorias, feitos com o [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem) |

```
Bank (app) → um módulo por jornada → BankComponents → BankCore
```

## Usar no app

O módulo mostra só a porta de entrada. Ela recebe os contratos do [BankCore](../BankCore/README.md), e o `AppContainer` escolhe quem os cumpre:

```swift
BillsView(repository: repository, options: repository)
```

Quando uma tela abre a de outro módulo, ela recebe quem a cria. O app liga as duas:

```swift
BudgetView(repository: repository) { CategoriesView(repository: repository) }
```

`HomeView` abre várias, então pede por `HomeDestination`. Um destino novo entra lá como `case`, e o app não compila até dizer qual é a tela.

## Criar um módulo

1. Crie `Sources/BankNome` e `Tests/BankNomeTests`. Para uma tela que já existe, use `git mv`, para o histórico continuar.
2. No `Package.swift`, acrescente o nome em `screens`.
3. No `project.yml`, ponha o produto nas dependências do app e os testes em `testTargets`. Rode `xcodegen`.
4. Deixe `public` só a tela de entrada. O `init` dela recebe os contratos e cria o ViewModel.
5. No `AppContainer`, crie a tela e ligue às outras.
6. O dublê que só ela usa fica com os testes dela. O que outro módulo também usa fica em `BankTestSupport`, no pacote `BankCore`.

O commit do design system aparece aqui e no `project.yml`. Troque os dois juntos: com commits diferentes, o Xcode não resolve os pacotes.

## Testes

O design system só existe no iOS, então eles rodam no simulador, com os do app: `Cmd + U` no Xcode, ou o CI.

Os da conexão ficam em `BankTests`, porque passam pelo cliente do servidor e pela chave do aparelho, que são do app.
