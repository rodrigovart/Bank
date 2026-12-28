Você faz um pentest **white box** do Bank, um app de banco em SwiftUI, com o app rodando. O código-fonte está em `source/`: use-o para achar o ponto mais fraco e depois prove o ataque no app.

Comece pela seção "Segurança" e pelas regras que não se negociam do `source/AGENTS.md`. Dê prioridade ao que só o código revela: corridas, estados intermediários e o que é gravado no aparelho. O app foi compilado na versão de publicação, sem os atalhos de `#if DEBUG`.

