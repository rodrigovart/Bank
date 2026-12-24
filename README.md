# VartBank

Banco simulado em SwiftUI — app de portfólio iOS que recria, em escala reduzida, as jornadas de um banco digital: saldo e extrato, Pix, cartões e simulação de crédito consignado.

> **Aviso:** projeto de estudo e portfólio. Nenhum dado é real, nenhuma transação é processada e não há integração com nenhuma instituição financeira. Os dados são gerados localmente por um repositório mock.

## O que o app faz

- **Home** — saldo, atalhos de ações e últimas transações
- **Extrato** — lista de transações com filtro por tipo (entrada/saída) e busca
- **Pix** — envio de Pix com validação de chave, valor e saldo, com confirmação
- **Cartões** — cartão virtual e físico, fatura e limite disponível
- **Crédito consignado** — simulação de empréstimo com parcelas, taxa e valor total

## Arquitetura

Clean Architecture, com separação em camadas e dependências apontando para dentro:

```
VartBank/
├── App/                  # Entry point e injeção de dependências (AppContainer)
├── Core/
│   ├── Models/           # Entidades de domínio: Account, Transaction, BankCard, CreditOffer
│   ├── Services/         # Contratos (BankRepository) e implementação mock (MockBankRepository)
│   └── Utils/            # Formatadores de moeda e data
├── DesignSystem/         # Cores, tipografia e componentes reutilizáveis
└── Features/
    ├── Home/             # HomeView + HomeViewModel
    ├── Statement/        # Extrato
    ├── Pix/              # Envio de Pix
    ├── Cards/            # Cartões
    └── Credit/           # Simulação de crédito consignado
VartBankTests/             # Testes unitários (XCTest)
```

Regras da arquitetura:

- **Views** são SwiftUI e só conversam com seu ViewModel.
- **ViewModels** (`ObservableObject`) orquestram os casos de uso e expõem estado para a View.
- **Serviços** são acessados por protocolo (`BankRepository`), nunca por implementação concreta — o que permite trocar o mock por uma API real sem tocar nas Features.
- **Dados** são carregados com `async/await`, com estado explícito de carregamento e erro.
- Não há lógica de negócio dentro de Views.

## Stack

- Swift 5, SwiftUI, iOS 17+
- Clean Architecture + MVVM
- `async/await`, `ObservableObject` / `@StateObject`
- SwiftData-ready: os modelos são structs simples, prontos para persistência
- XCTest — testes de formatação, validação de Pix e simulação de crédito
- XcodeGen — o `.xcodeproj` é gerado a partir de `project.yml`

## Como rodar

Pré-requisitos: Xcode 16+ e XcodeGen (`brew install xcodegen`).

```bash
git clone https://github.com/rodrigovart/VartBank.git
cd VartBank
xcodegen
open VartBank.xcodeproj
```

Depois selecione o scheme **VartBank**, um simulador iPhone e rode com `Cmd + R`. Os testes rodam com `Cmd + U`.

## Testes

- `CurrencyFormatterTests` — formatação de valores em BRL
- `PixTransferValidationTests` — validação de chave, valor e saldo insuficiente
- `CreditSimulatorTests` — cálculo de parcelas e valor total do crédito

## Roadmap

- [ ] Persistência com SwiftData (saldo e transações salvos localmente)
- [ ] Widget com o saldo na tela inicial (WidgetKit)
- [ ] Biometria para confirmar o Pix (LocalAuthentication)
- [ ] Módulos em Swift Package separados por feature
- [ ] CI com GitHub Actions (build + testes a cada push)

## Autor

Rodrigo Vart — Desenvolvedor iOS Sênior · [LinkedIn](https://www.linkedin.com/in/rodrigovart) · rodrigovart@gmail.com
