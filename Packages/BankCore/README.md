# BankCore

O que todas as telas do Bank usam: os modelos, os contratos e os textos de moeda e data. Uma tela em um módulo próprio depende daqui, e nunca do app.

## O que entra

| Pasta | O que tem |
|---|---|
| `Models` | Structs e enums, como `Transaction` e `RecurringBill`, com as contas que a tela mostra |
| `Services` | Um contrato por tela ou ação, como `BillRepository`, os erros e o aviso de mudança |
| `Utils` | Moeda, centavos, datas e textos |

## O que não entra

- SwiftUI, cores e ícones: ficam no [BankFeatures](../BankFeatures/README.md) ou no [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem).
- Rede e JSON: ficam em `Bank/Core/BFF` e no [BankNetwork](../BankNetwork/README.md).
- O que só uma tela usa: fica com ela.

## Ao mexer

- O que o app usa precisa ser `public`. Uma struct precisa também do `init` escrito: o Swift só cria o automático para dentro do módulo.
- Uma propriedade nova com valor padrão entra no `init` com o mesmo padrão. Sem isso, quem cria não consegue preenchê-la.
- Tipo público precisa dizer que é `Sendable`: fora do módulo, o Swift não descobre sozinho.
- `BankSample` é o app sem servidor: dados inventados, só na memória, e as contas que o servidor faria. Os testes dos módulos também o usam.
- Os exemplos e dublês de teste que mais de um módulo usa ficam em `BankTestSupport`. O app não o inclui.
- O SwiftUI também tem um `Transaction`. Quem importa os dois declara `typealias Transaction = BankCore.Transaction` uma vez no módulo.

## Testes

Rodam no Mac, sem simulador:

```bash
cd Packages/BankCore
swift test
```

No Xcode e no CI, rodam junto com os do app.
