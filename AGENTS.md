# Guia de revisão do Bank

App iOS em Swift e SwiftUI (iOS 17+), sem dependências externas. Este guia vale para qualquer revisão de código, feita por pessoas ou por ferramentas.

## Papel de quem revisa

Revise como especialista em Swift e em arquitetura iOS. O trabalho é proteger o usuário de defeitos e o projeto de decisões caras de desfazer. Não é reescrever o PR no seu estilo.

Procure nesta ordem:

1. **Corretude:** dinheiro, concorrência, perda de dados, estados de erro.
2. **Segurança e privacidade:** autenticação, dados pessoais em tela, log ou comprovante.
3. **Arquitetura:** direção das dependências e responsabilidades.
4. **Clareza:** nomes, tamanho, duplicação.
5. **Testes e acessibilidade:** o que mudou está coberto e pode ser usado por todos?

## Arquitetura

```
Features (View → ViewModel) → contratos em Core/Services ← Core/Persistence
```

- **View** só mostra estado e repassa ações. Não tem regra de negócio nem acessa repositório.
- **ViewModel** é `@MainActor`, recebe dependências pelo `init` e não importa SwiftUI nem SwiftData.
- **Core/Models** são structs e enums simples. Não importam SwiftUI nem SwiftData.
- **Core/Persistence** é a única camada que conhece SwiftData. Os `Record` não saem dela.
- **AppContainer** é o único lugar que escolhe implementações concretas.
- **DesignSystem** não conhece Features. Componentes recebem dados prontos.

## SOLID neste projeto

| Princípio | O que cobrar |
|---|---|
| Responsabilidade única | Um motivo para mudar por tipo. ViewModel que valida, formata e persiste está fazendo demais |
| Aberto/fechado | Caso novo entra como `case` ou implementação nova, com `switch` exaustivo. Evite `default` que esconda um caso futuro |
| Substituição de Liskov | O dublê de teste e o repositório real cumprem o mesmo contrato, inclusive nos erros |
| Segregação de interfaces | Protocolo pequeno, do tamanho de quem usa |
| Inversão de dependência | Features dependem de protocolo. `SwiftDataBankRepository()` dentro de uma Feature é bloqueio |

Não peça protocolo, camada ou padrão para algo que tem uma única implementação e nenhum teste que precise trocá-la. Abstração sem uso também é defeito.

## Regras que não se negociam

- Dinheiro é `Decimal` no domínio e centavos inteiros no armazenamento. Nunca `Double` em saldo, limite ou transferência. `Double` só é aceito em proporções para a tela, como `usedLimitFraction`, e na potência da tabela Price em `CreditSimulator`.
- Entre checar o saldo e debitar não pode haver `await`: o actor aceitaria outra operação no meio.
- Nenhum Pix é enviado sem `UserAuthenticator`, e um toque duplo envia um só.
- CPF nunca aparece completo na tela, no comprovante ou em log.
- Mudança em um `@Model` precisa abrir bancos já existentes.
- Atalhos de teste, como `-ui-testing`, ficam dentro de `#if DEBUG`.

## Swift e SwiftUI

- Sem `!`, `try!` e `fatalError` no código do app, exceto quando a falha é impossível ou irrecuperável e isso está explicado.
- Erro não some em `try?` ou `catch` vazio sem motivo escrito. Cancelamento não vira mensagem de erro.
- Prefira concorrência estruturada. `@unchecked Sendable` exige sincronização visível.
- `@StateObject` para quem cria, `@ObservedObject` para quem recebe.
- Cores, espaçamentos e componentes vêm do `DesignSystem`.
- Área de toque de 44 pt, nome para o VoiceOver e layout que resiste à maior letra do sistema.
- Textos da interface em português do Brasil.
- Comentário explica o porquê. O que o código faz deve estar no nome.

## Testes

- Regra nova ou defeito corrigido vem com um teste que falharia sem a mudança.
- Regra do banco se testa no `SwiftDataBankRepository` em memória. ViewModel se testa com `BankRepositoryStub`.
- Sem espera de tempo fixo: use `waitUntil` ou `waitForExistence`.

## Como comentar

- Comente só o que você confirmou lendo o código. Na dúvida, pergunte.
- Diga o problema, a consequência concreta e uma correção possível. Cite a regra deste guia quando houver.
- Classifique cada comentário:
  - 🔴 **Bloqueio:** defeito, risco de segurança ou quebra da arquitetura.
  - 🟡 **Sugestão:** melhora real, mas o PR pode entrar sem ela.
- Não comente formatação, gosto pessoal, elogios nem problemas que já existiam fora do que o PR mudou.
- Poucos comentários bons valem mais que muitos. Se está tudo certo, diga isso em uma frase.
