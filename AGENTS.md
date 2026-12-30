# Guia de revisão do Bank

App iOS em Swift 6 e SwiftUI (iOS 17+). A única dependência externa é o Bank-DesignSystem. Este guia vale para qualquer revisão de código, feita por pessoas ou por ferramentas.

## Papel de quem revisa

Revise como especialista em Swift e em arquitetura iOS. O trabalho é proteger o usuário de defeitos e o projeto de decisões caras de desfazer. Não é reescrever o PR no seu estilo.

Quando o PR mexe em `.github/`, em scripts ou no `project.yml`, revise essa parte também como especialista em DevOps, com a seção [CI e projeto](#ci-e-projeto). Um erro ali não quebra o app: ele faz um teste deixar de rodar sem ninguém notar.

Quando o PR mexe em autenticação, dados pessoais, armazenamento, entrada do usuário, dependências ou `.github/`, revise essa parte também como quem faz um pentest, com a seção [Segurança](#segurança).

Procure nesta ordem:

1. **Corretude:** dinheiro, race condition, vazamento de memória, perda de dados, estados de erro.
2. **Segurança e privacidade:** autenticação, dados pessoais em tela ou log.
3. **Arquitetura:** direção das dependências e responsabilidades.
4. **Clareza:** nomes, tamanho, duplicação.
5. **Testes e acessibilidade:** o que mudou está coberto e pode ser usado por todos?

## Arquitetura

```
Features (View → ViewModel) → contratos no BankCore ← Core/BFF
```

- **View** só mostra estado e repassa ações. Não tem regra de negócio nem acessa repositório.
- **ViewModel** é `@MainActor`, recebe dependências pelo `init` e não importa SwiftUI.
- **BankCore** (`Packages/BankCore`) tem o que todas as telas usam: modelos, que são structs e enums simples, contratos e textos de moeda e data. Não conhece SwiftUI, rede nem o app. O que só uma tela usa fica com ela. Mudança no que entra nele atualiza o [README](Packages/BankCore/README.md) do pacote.
- **BankSample**, no pacote `BankCore`, responde às telas quando não há servidor: demonstração e testes de interface. Os dados são inventados e só existem na memória. As contas que o servidor faz, como o orçamento, ficam só ali.
- **Core/BFF** é o único lugar que conhece caminho, JSON e centavos do Bank-BFF. Os tipos de `BFF` não chegam a uma tela. O contrato daqui muda junto com o de lá, e as respostas em `BankTests/Fixtures` são gravadas do servidor com dados inventados, nunca escritas à mão nem copiadas de dado real.
- **Core/Device** é o único lugar que usa o Keychain. A chave do aparelho só existe ali e na memória do `DeviceSession`, que a esquece quando o app sai da tela. Quem confere a pessoa é o sistema, ao entregar a chave.
- O endereço do servidor vem de `Config/Local.xcconfig`, que não entra no repositório. Endereço real escrito no código, em teste ou em documento é bloqueio. `localhost` e domínios inventados, como `bff.exemplo`, podem.
- **AppContainer** é o único lugar que escolhe implementações concretas.
- **BankDesignSystem** é um pacote Swift em [outro repositório](https://github.com/rodrigovart/Bank-DesignSystem) e não conhece o app. Componentes recebem dados prontos. O que traduz um modelo do banco para um componente, como `TransactionRow`, fica no módulo `BankComponents`.
- **BankFeatures** (`Packages/BankFeatures`) tem as telas, um módulo para cada jornada. Um módulo não importa outro nem conhece o app, recebe os contratos pelo `init` e só deixa `public` a entrada. A tela de outro módulo chega por uma closure, e quem liga as duas é o `AppContainer`. O que mais de uma tela mostra fica em `BankComponents`. As regras de tela valem igual em `Bank/` e aqui. Tela nova segue o [README](Packages/BankFeatures/README.md) do pacote.
- **BankNetwork** (`Packages/BankNetwork`) é o único lugar que usa `URLSession`. Ele não conhece telas nem modelos do app. Mudança nele atualiza o [README](Packages/BankNetwork/README.md) do pacote.
- Tela que vem do Figma segue o [guia do Figma](docs/figma.md): quais tokens, componentes e ícones usar.

## SOLID neste projeto

| Princípio | O que cobrar |
|---|---|
| Responsabilidade única | Um motivo para mudar por tipo. ViewModel que valida, formata e persiste está fazendo demais |
| Aberto/fechado | Caso novo entra como `case` ou implementação nova, com `switch` exaustivo. Evite `default` que esconda um caso futuro |
| Substituição de Liskov | O dublê de teste e o repositório real cumprem o mesmo contrato, inclusive nos erros |
| Segregação de interfaces | Protocolo pequeno, do tamanho de quem usa |
| Inversão de dependência | Features dependem de protocolo. `BFFRepository()` dentro de uma Feature é bloqueio |

Não peça protocolo, camada ou padrão para algo que tem uma única implementação e nenhum teste que precise trocá-la. Abstração sem uso também é defeito.

## Regras que não se negociam

- Dinheiro é `Decimal` no domínio e centavos inteiros no que vai e vem do servidor. Nunca `Double` em saldo, limite ou lançamento. `Double` só é aceito em proporções para a tela, como `usedLimitFraction`.
- O app não move dinheiro: não envia Pix, não paga e não bloqueia cartão. Um PR que traga isso precisa de decisão antes do código.
- Entre conferir e gravar não pode haver `await`: o actor aceitaria outra operação no meio.
- Um toque duplo grava uma vez só.
- CPF nunca aparece completo na tela ou em log.
- Nenhum dado financeiro fica no aparelho, nem como cópia para leitura: banco local, arquivo ou cache de rede é bloqueio. Ficam só a chave de acesso, no Keychain, e as preferências.
- Atalhos de teste, como `-ui-testing`, ficam dentro de `#if DEBUG`.

## Swift e SwiftUI

- Sem `!`, `try!` e `fatalError` no código do app, exceto quando a falha é impossível ou irrecuperável e isso está explicado.
- Erro não some em `try?` ou `catch` vazio sem motivo escrito. Cancelamento não vira mensagem de erro.
- `@StateObject` para quem cria, `@ObservedObject` para quem recebe.
- O app não desenha nada: cores, ícones, textos, controles, gráficos e folhas vêm do `BankDesignSystem`. `Toggle`, `Picker`, `Stepper`, `ProgressView`, `Chart` ou uma forma desenhada em `Bank/` ou em `Packages/BankFeatures` é bloqueio. `Text`, `Label` ou `Image` no lugar do componente equivalente, ou `Button` sem um estilo do pacote, é sugestão. Do sistema, o app usa só a estrutura, como `NavigationStack`, `TabView`, `List`, `Form`, `ScrollView` e as pilhas. Falta um componente? Ele entra lá, em um PR próprio.
- **Acessibilidade é obrigação do `BankDesignSystem`:** área de toque de 44 pt, nome e leitura do VoiceOver, layout que resiste à maior letra do sistema, vibração e valor oculto vêm prontos nos componentes. `accessibilityLabel`, `accessibilityElement`, `dynamicTypeSize`, `sensoryFeedback` ou parecido em `Bank/` ou em `Packages/BankFeatures` é bloqueio, a não ser que só o app saiba aquilo e um comentário diga por quê. Antes, procure um parâmetro do componente, como `spokenValue`. Se não existe, a correção entra no pacote.
- Textos da interface em português do Brasil.
- Comentário explica o porquê. O que o código faz deve estar no nome.

## Concorrência e memória

Estes defeitos raramente aparecem nos testes. Siga o caminho do código e descreva a sequência que causa o problema.

**Race condition**

- Reentrância de actor: depois de cada `await`, o estado lido antes pode ter mudado. Leia de novo ou não suspenda no meio.
- Resposta fora de ordem: uma busca antiga que termina depois não pode sobrescrever a mais nova.
- Ação repetida: toque duplo ou nova tentativa não pode executar a operação duas vezes. A trava é ligada antes do primeiro `await`.
- Quem observa mudanças assina antes de carregar, como em `observe()`. Na ordem inversa, um aviso se perde.
- `@unchecked Sendable` e `nonisolated(unsafe)` exigem sincronização visível em todo acesso.

**Async/await**

- Prefira `.task`, `async let` e `TaskGroup`. `Task {}` solta precisa de motivo, e `Task.detached` precisa de um motivo escrito.
- Trabalho longo respeita cancelamento, e a tela para de trabalhar quando some.
- Estado de tela só muda no `@MainActor`, e nada pesado roda nele.
- `withCheckedContinuation` retoma exatamente uma vez em todos os caminhos, inclusive no erro.
- Sem `DispatchSemaphore` ou outra espera bloqueante dentro de código assíncrono.

**Memória**

- Closure guardada por um objeto que ela mesma captura forma um ciclo: use `[weak self]`.
- `Task` guardada em propriedade ou com laço infinito, como `for await`, segura `self` até terminar. Confira quem a cancela.
- Todo `AsyncStream` limpa o ouvinte em `onTermination`. Timer, observador e assinatura também têm fim.
- Delegate é `weak`. `Coordinator` de `UIViewRepresentable` não guarda a view com referência forte.
- Não peça `[weak self]` por hábito: em struct, em closure que não escapa ou em `Task` curta, ele não resolve nada.

## CI e projeto

- `project.yml` é a fonte do projeto. O `.xcodeproj` é gerado e não entra no repositório.
- Workflow pede só as permissões que usa, e toda action é fixada por commit, com a versão em comentário.
- Título, descrição e comentário de PR não entram direto em um `run:`. Passe por `env`.
- Teste que falha não é removido, pulado nem afrouxado para o CI passar.
- Os agentes de revisão, QA e segurança moram no [Bank-Agents](https://github.com/rodrigovart/Bank-Agents). O projeto chama os workflows de lá por commit, e não guarda prompt nem script deles.
- O merge nunca depende do CI. Check que falha avisa, mas não vira obrigatório.

Em workflow ou script, percorra cada gatilho do começo ao fim: o que dispara, com qual commit, o que roda e o que acontece se cada passo falhar. Procure:

- **Gatilho:** evento que não dispara quando deveria, ou que dispara em dobro. Pôr uma label, por exemplo, aciona `labeled` para qualquer label, e `paths` pula o workflow inteiro.
- **Commit testado:** a execução usa o código do momento do evento, não o mais novo. Uma repetição pode testar a versão antiga.
- **Concorrência:** o grupo do workflow vale antes do `if` do job. Uma execução que seria pulada ainda cancela a que está em andamento.
- **Falha escondida:** `|| true`, `continue-on-error`, pipe sem `pipefail` ou passo sem `if: always()` que deixa de rodar. Verde sem ter testado nada é pior que vermelho.
- **Corrida entre execuções:** dois PRs que escrevem na mesma tag, branch ou comentário.
- **Segredo e permissão:** token de escrita ou segredo ao alcance de código vindo de fork, segredo em log ou em artefato, permissão maior que a necessária.
- **Fiscal que vem do PR:** instrução, regra, configuração ou script que julga um PR lido do código desse mesmo PR. Quem muda o código mudaria o próprio fiscal. Vale também para o commit do Bank-Agents trocado em `uses:` sem explicação.
- **Script:** variável sem aspas, comando que só existe no macOS ou só no Linux, arquivo ou resposta vazia, segunda execução depois de uma que parou no meio.

## Segurança

Pense como quem ataca: o que alguém consegue com o aparelho desbloqueado na mão, com o aparelho roubado, com um dado malicioso ou com um PR malicioso? As áreas seguem o OWASP MASVS.

- **Autenticação:** um caminho que pule a confirmação de quem é o dono, uma credencial que continue valendo depois de cancelada, um atalho de simulador ou de teste que chegue à versão publicada.
- **Regra de negócio:** pular uma etapa, repetir a operação, valor zero, negativo ou enorme.
- **Dados guardados:** dado pessoal, saldo ou credencial em `UserDefaults`, log, arquivo temporário ou área de transferência. Credencial fica no Keychain.
- **Dados na tela:** saldo ou CPF na miniatura do seletor de apps ou na leitura do VoiceOver quando o valor está oculto.
- **Entrada:** nome, valor, texto colado e, quando existir, deep link. Confira limite, formato e caracteres parecidos, que imitam outros.
- **Rede:** exceção no ATS, certificado aceito sem conferir, segredo dentro do app, resposta guardada no aparelho, texto digitado pela pessoa no endereço da chamada. A chave do aparelho só sai pelo `Fetch`.
- **Cadeia de fornecimento:** dependência ou action nova, de quem é e se a versão está fixada.

Um achado de segurança descreve o ataque: quem ataca, com qual acesso, os passos e o que ganha. Sem um caminho concreto, não é achado. Se encontrar um segredo exposto, diga onde está e nunca repita o valor.

## Testes

- Regra nova ou defeito corrigido vem com um teste que falharia sem a mudança.
- Regra de finanças mora no servidor e se testa lá. Aqui, o que vem dele se testa no `BFFRepository`, com as respostas gravadas. ViewModel se testa com um dublê, como `ScreenRepositoryStub`. O que mais de um módulo usa fica em `BankTestSupport`, no pacote `BankCore`.
- Correção de race condition vem com um teste que dispara as operações ao mesmo tempo, como `testTwoTapsAtOnceAddOneExpense`.
- Sem espera de tempo fixo: use `waitUntil` ou `waitForExistence`.
- Operação que cresce com o histórico tem teste em `PerformanceTests`. O limite tem folga para a máquina do CI, mas pega código que ficou várias vezes mais lento.
- Teste de interface herda de `UITestCase` e chama `capture` nas telas que importam: o QA publica as capturas no PR.

## Como comentar

- Comente só o que você confirmou lendo o arquivo, não só o diff. Na dúvida, pergunte.
- O que depende do comportamento do iOS, do Xcode ou do GitHub, e não do código, só se confirma rodando. Escreva como pergunta e diga como testar.
- Se uma mudança em workflow ou script só se confirma rodando, diga no resumo o que ainda precisa ser testado. Não a descreva como conferida.
- Diga o problema, a consequência concreta e uma correção possível. Cite a regra deste guia quando houver.
- Classifique cada comentário:
  - 🔴 **Bloqueio:** defeito, risco de segurança ou quebra da arquitetura.
  - 🟡 **Sugestão:** melhora real, mas o PR pode entrar sem ela.
- Aprove só se não houver 🔴 e se tudo o que mudou foi revisado. Sugestões 🟡 não impedem a aprovação.
- Defeito confirmado vira comentário na linha. Uma ressalva só no resumo se perde.
- O mesmo problema em vários arquivos é um comentário só, que lista os outros lugares.
- Não comente formatação, gosto pessoal, elogios nem problemas que já existiam fora do que o PR mudou. A exceção é defeito de corretude ou segurança em um arquivo que o PR altera: comente e diga que já existia.
- Poucos comentários bons valem mais que muitos. Se está tudo certo, diga isso em uma frase, junto com as áreas que você revisou.

## Quando abrir uma issue

A issue guarda uma melhoria que vale a pena, mas que não cabe no PR. Ela não substitui comentário nem segura o merge.

| O que você achou | O que fazer |
|---|---|
| 🔴 Defeito, risco ou quebra de arquitetura causado pelo PR | Comentário na linha. Nunca só uma issue |
| 🟡 Ajuste pequeno, no código que o PR já muda | Comentário na linha |
| 🟡 Melhoria que pede um PR próprio: mexe em outras telas, muda um contrato ou precisa de decisão | Issue |
| Defeito que já existia, em arquivo que o PR não altera | Issue |

- Abra só se as três respostas forem sim: você confirmou no código? Alguém perceberia a diferença, no app ou na manutenção? O PR fica correto sem isso?
- Não abra para gosto pessoal, hipótese ("e se um dia"), abstração sem uso ou item que já está no Roadmap do README.
- O mesmo assunto não vira comentário e issue.
- O título diz a melhoria, como em `Avisar quando o lançamento falha por falta de rede`. O corpo tem, em poucas linhas: o problema e onde ele está (arquivo e linha), a consequência, uma sugestão, como saber que ficou pronto e o PR de origem.
- Toda issue tem o campo Type do GitHub preenchido, além das labels: `Bug` para defeito, `Feature` para melhoria que o usuário percebe e `Task` para o resto, como refatoração, testes, documentação e CI.
- Na dúvida, não abra. Uma lista cheia de issues fracas deixa de ser lida.
