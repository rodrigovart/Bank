# Bank

[![CI](https://github.com/rodrigovart/Bank/actions/workflows/ci.yml/badge.svg)](https://github.com/rodrigovart/Bank/actions/workflows/ci.yml)

Controle de finanças em SwiftUI: um app de portfólio iOS que junta contas e cartões e mostra para onde o dinheiro foi.

> **Aviso:** projeto de estudo e portfólio. O app não movimenta dinheiro. Sem um servidor configurado, ele abre com dados fictícios, que ficam só na memória. Com um, mostra os dados que estão nele e não guarda cópia no aparelho.

<p>
  <img src="docs/images/inicio.png" width="19%" alt="Tela do mês com o saldo, as entradas, os gastos e o saldo nos bancos">
  <img src="docs/images/extrato.png" width="19%" alt="Extrato com busca, resumo do mês e filtro por banco">
  <img src="docs/images/orcamento.png" width="19%" alt="Orçamento do mês, com o que ainda dá para gastar e cada categoria">
  <img src="docs/images/gastos.png" width="19%" alt="Gráfico de gastos por categoria">
  <img src="docs/images/bancos.png" width="19%" alt="Bancos, com as contas, os cartões, a próxima fatura e o limite de cada um">
</p>
<p>
  <img src="docs/images/inicio-escuro.png" width="19%" alt="Tela inicial no modo escuro">
  <img src="docs/images/inicio-azul.png" width="19%" alt="Tela inicial com a paleta azul">
  <img src="docs/images/contas-fixas.png" width="19%" alt="Contas fixas do mês, com o que falta pagar e uma sugestão">
  <img src="docs/images/ano.png" width="19%" alt="Últimos 12 meses, com o saldo dos meses fechados e as entradas e os gastos de cada um">
  <img src="docs/images/gastos-por-conta.png" width="19%" alt="Gastos do mês em cada conta e cartão">
</p>

## O que o app faz

- **Mês:** quanto entrou, quanto saiu e o que sobrou, com o saldo de cada banco, as faturas abertas e um gráfico de para onde o dinheiro foi
- **Lançar à mão:** registre um gasto ou uma entrada em dinheiro, ou o que o banco não traz. O que você lançou também pode ser apagado, e o saldo do banco não muda
- **Contas fixas:** o que falta pagar no mês e quando vence. O app marca sozinho a que aparece no Extrato com o mesmo nome e pergunta sobre um gasto que se repete
- **Orçamento:** quanto ainda dá para gastar no mês e por dia, já separando as contas fixas a pagar, e como está cada categoria
- **Ano:** entradas e gastos dos últimos 12 meses, no total ou de uma categoria, com a média dos meses fechados
- **Extrato:** transações do mês escolhido, por dia, com busca em todos os meses, filtro e os gastos por categoria ou por conta e cartão
- **Várias contas:** cada transação mostra a conta ou o cartão de onde saiu, e o Extrato filtra por banco
- **Categorias:** 15 para começar, cada uma com seu ícone. Em Ajustes, dá para criar, mudar, pôr um limite por mês e apagar sem perder lançamentos
- **Detalhe do lançamento:** toque em um para trocar a categoria, usar a mesma sempre naquele lugar ou tirá-lo das somas
- **Sem contar em dobro:** pagar a fatura e transferir entre as próprias contas aparecem no Extrato, mas ficam fora das somas
- **Parcelas e pendentes:** a lista mostra qual é a parcela e o que o banco ainda não confirmou
- **Bancos:** um cartão na cor de cada um, com o logo ou as iniciais, as contas, os cartões, a próxima fatura, quanto do limite já foi usado e quando os dados chegaram
- **Ocultar valores:** um toque esconde saldos, extrato, gastos, faturas e limites em todas as telas
- **Seus dados no seu servidor:** o app lê e grava no Bank-BFF. No iPhone fica só a chave de acesso, protegida por Face ID. Um aparelho conectado gera o código para conectar outro
- **Ajustes:** aparência clara, escura ou automática, quatro cores para o app e as categorias

O app só mostra o que está nos bancos: não move dinheiro nem muda cartão. Ele funciona com VoiceOver e com a maior letra do sistema.

## Novidades da 0.3.0

O app passa a mostrar os dados de verdade, que ficam no seu servidor:

- **Seu servidor:** o app lê e grava no [Bank-BFF](https://github.com/rodrigovart/Bank-BFF). Sem um servidor, continua abrindo com dados de exemplo
- **Conectar com um código:** o iPhone recebe uma chave protegida por Face ID, e um aparelho conectado gera o código para conectar outro
- **Bancos:** a aba nova junta contas, cartões, faturas e limites de cada banco, em um cartão na cor dele, com o logo ou as iniciais
- **Nenhum dado financeiro no aparelho**, nem como cópia
- Saem o Pix, a simulação de crédito e o bloqueio de cartão: o app só mostra, não move dinheiro

O que foi lançado à mão até a 0.2.0 ficava só no iPhone. Ele não vai para o servidor e é apagado quando a 0.3.0 abre.

## Novidades da 0.2.0

O Bank vira um controle de finanças:

- **Mês:** entradas, gastos e saldo na tela inicial, com o que há em cada banco e para onde o dinheiro foi
- **Lançamentos à mão, contas fixas e orçamento por categoria**
- **Ano:** os últimos 12 meses lado a lado, e os gastos do mês por conta e cartão
- **Extrato:** um mês por vez, com filtro por banco, parcelas e compras pendentes
- **Categorias editáveis**, com ícone, limite por mês e a opção de usar sempre a mesma em um lugar
- **Sem contar em dobro:** pagar a fatura e transferir entre as próprias contas ficam fora das somas

Quem já usava o app mantém os dados que tinha. Os exemplos de 12 meses só aparecem em uma instalação nova.

## Novidades da 0.1.2

- "Ocultar valores" vale em todas as telas, e não só no Início
- A miniatura do app no seletor do iPhone não mostra seus dados
- Desbloquear o cartão pede Face ID, Touch ID ou senha
- O banco de dados do app fica cifrado com o iPhone bloqueado e não vai para o backup

## Novidades da 0.1.0

- Tela de Ajustes, com modo escuro e quatro cores: verde, azul, roxo e laranja
- Aviso de sucesso ou erro depois de cada ação, e esqueleto enquanto os dados carregam
- Ícones do Material e telas montadas com os componentes do [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem)
- Gastos por categoria legíveis com a maior letra do sistema
- Testes de desempenho com anos de histórico
- Agentes de revisão de código, QA e segurança nos PRs, e tag automática a cada entrada na `master`

## Arquitetura

MVVM com camadas separadas. Cada tela depende de um contrato do tamanho dela, como `HomeRepository`, nunca de onde os dados estão.

```
Bank/
├── App/                  # Entrada, abas e injeção de dependências (AppContainer)
├── Core/
│   ├── BFF/              # As rotas do Bank-BFF, uma função para cada, e a tradução para os modelos das telas (BFFRepository)
│   └── Device/           # A chave deste iPhone no Keychain, liberada por Face ID
└── Resources/            # Ícone e cor de destaque
BankTests/                # Tradução das respostas do servidor, conexão e desempenho com anos de histórico
BankUITests/              # Jornadas completas e auditoria de acessibilidade
Packages/BankCore/        # Modelos, contratos (um por tela ou ação), textos de moeda e data, e os dados de exemplo
Packages/BankFeatures/    # As telas, um módulo por jornada, com os testes de cada uma
Packages/BankNetwork/     # Faz as chamadas ao Bank-BFF
```

Cores, ícones e componentes ficam no [Bank-DesignSystem](https://github.com/rodrigovart/Bank-DesignSystem), um pacote Swift com versão própria e um app de catálogo que mostra tudo. O `project.yml` escolhe qual versão usar.

O que todas as telas usam fica no pacote [BankCore](Packages/BankCore/README.md), para as telas não dependerem do app. Elas ficam no [BankFeatures](Packages/BankFeatures/README.md): cada jornada é um módulo, nenhum conhece outro, e quem liga as telas é o `AppContainer`.

As chamadas ao servidor ficam no pacote [BankNetwork](Packages/BankNetwork/README.md), dentro deste repositório, com receitas, erros e como testar.

### Decisões

| Decisão | Motivo |
|---|---|
| Nenhum dado fica no aparelho, nem para leitura | Um iPhone perdido não leva junto o histórico, e só há um lugar para corrigir |
| Sem chave, ou com uma cancelada, o app abre na tela de conectar | Nenhuma aba teria o que mostrar |
| Quem cria escolhe o `id` e o repete se a resposta se perder | O servidor não grava duas vezes |
| Dinheiro trocado com o servidor em centavos inteiros | Um número com vírgula no JSON pode perder centavos |
| O banco local das versões até a 0.2.0 é apagado quando o app abre | O que o app não usa mais não pode sobrar no aparelho |
| Repositório avisa quando algo muda (`changes()`) | Cada tela se atualiza sozinha, sem conhecer as outras |
| Os testes do BFF usam respostas gravadas do servidor | Uma mudança no contrato aparece no teste, e não na tela |

O plano completo está em [docs/plans](docs/plans/2026-12-24-evolucao-bank.md).

## Como rodar

Pré-requisitos: Xcode 16+ e XcodeGen (`brew install xcodegen`).

```bash
git clone https://github.com/rodrigovart/Bank.git
cd Bank
xcodegen
```

O comando gera o `Bank.xcodeproj` e já o abre no Xcode. Para só gerar, use `CI=1 xcodegen`.

### Conectar ao servidor (opcional)

Sem isto, o app abre com dados de exemplo, e o que você mudar some quando ele fechar.

1. Copie `Config/Local.xcconfig.example` para `Config/Local.xcconfig` e ponha o endereço do seu [Bank-BFF](https://github.com/rodrigovart/Bank-BFF). O Git ignora esse arquivo.
2. Rode `xcodegen` e abra o app.
3. Gere um código: no servidor, com `npm run pair`, ou em um aparelho já conectado, em **Ajustes → Seus dados → Conectar outro aparelho**.
4. O app abre na tela de conectar. Digite o código: ele vale por 10 minutos e só uma vez. Depois, a conexão fica em **Ajustes → Seus dados**.

A chave fica no Keychain deste iPhone, liberada por Face ID ou pelo código do aparelho. Quando o app sai da tela, ela sai da memória.

Selecione o scheme **Bank** e um simulador de iPhone. `Cmd + R` roda o app e `Cmd + U` roda os testes.

## Stack

Swift 6, SwiftUI, XCTest, XcodeGen e GitHub Actions. iOS 17+. A única dependência externa é o Bank-DesignSystem.

## Fluxo de branches

`master` guarda o que foi lançado e só recebe `release/*` e `hotfix/*`. O desenvolvimento acontece em `develop`, a partir de branches `feature/*` e `bugfix/*`.

O título do PR começa com o tipo da branch, como em `feature: Adiciona a tela de Ajustes`, e a descrição segue o [modelo](.github/pull_request_template.md). Quando algo foge disso, o PR recebe um aviso, mas o merge continua liberado.

Toda entrada na `master` ganha uma tag. Ela usa a versão do `project.yml` ou, se essa versão não subiu, aumenta o último número da tag anterior.

Cada PR passa por build e testes e por uma revisão automática, que segue as regras do [AGENTS.md](AGENTS.md). Melhorias que merecem um PR próprio viram [issues com a label `code-review`](https://github.com/rodrigovart/Bank/issues?q=is%3Aissue+label%3Acode-review).

O build e os testes unitários só rodam quando o PR mexe no app, nos testes ou no projeto.

Quando o PR abre, o QA roda os testes de interface e comenta o resultado com capturas de tela. Um agente explica as falhas, explora no simulador o que o PR mudou e mostra os problemas que encontrou, com os passos e a imagem. Se os testes passaram e não há problema novo, o QA aprova o PR. Ele não trava o merge, e um push novo não o repete: ponha a label `qa` antes de mesclar se o app mudou depois do comentário. A label só tem efeito em PR que muda o app, os testes de interface ou o próprio QA. O comentário traz também o tempo de abertura do app, só como informação. As imagens ficam na branch `qa-capturas`, que é automática.

Uma auditoria de segurança analisa o app inteiro toda segunda-feira pelo OWASP Mobile Top 10, com o código-fonte (white box) e só com o app (black box). Ela lê o código e o app compilado e também ataca o app rodando no simulador. Os achados conferidos viram [issues com a label `security`](https://github.com/rodrigovart/Bank/issues?q=is%3Aissue+label%3Asecurity). Para auditar um PR, ponha a label `auditoria`.

Os três agentes ficam no [Bank-Agents](https://github.com/rodrigovart/Bank-Agents), e cada workflow daqui aponta para um commit de lá. Assim, as instruções de quem julga um PR não vêm do próprio PR. As regras do AGENTS.md são lidas da `develop`: uma mudança nelas só vale depois do merge.

## Autor

Rodrigo Vart — Desenvolvedor iOS Sênior · [LinkedIn](https://www.linkedin.com/in/rodrigovart) · rodrigovart@gmail.com
