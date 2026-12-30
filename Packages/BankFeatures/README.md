# BankFeatures

As telas do Bank que já são módulos. Cada uma compila e é testada sem o app, e não conhece as outras.

| Módulo | O que tem |
|---|---|
| `BankComponents` | Traduz os modelos para os componentes do [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem), como `TransactionRow` e os ícones das categorias |
| `BankBills` | Contas fixas: a lista do mês, a sugestão e o editor |

```
Bank (app) → BankBills → BankComponents → BankCore
```

## Usar no app

O módulo mostra só a porta de entrada. Ela recebe os contratos do [BankCore](../BankCore/README.md), e o `AppContainer` escolhe quem os cumpre:

```swift
import BankBills

BillsView(repository: repository, options: repository)
```

## Levar outra tela para um módulo

1. Crie `Sources/BankNome` com `git mv`, para o histórico continuar, e `Tests/BankNomeTests`.
2. No `Package.swift`, acrescente o produto, o alvo e o alvo de teste, como os de `BankBills`.
3. No `project.yml`, ponha o produto nas dependências do app e os testes em `testTargets`. Rode `xcodegen`.
4. Deixe `public` só a tela de entrada. O `init` dela recebe os contratos e cria o ViewModel.
5. Se ela usava o `AppContainer`, passe o que faltar pelo `init`. Um módulo não abre a tela de outro: ele avisa o app por uma closure.
6. O dublê que só ela usa vai junto. O que outro módulo também usa fica em `BankTestSupport`, no pacote `BankCore`.

O commit do design system aparece aqui e no `project.yml`. Troque os dois juntos: com commits diferentes, o Xcode não resolve os pacotes.

## Testes

O design system só existe no iOS, então eles rodam no simulador, com os do app: `Cmd + U` no Xcode, ou o CI.
