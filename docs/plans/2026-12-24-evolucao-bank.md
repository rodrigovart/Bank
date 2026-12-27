# Evolução do Bank

**Objetivo:** sair de um conjunto de telas soltas para um app de portfólio com poucas jornadas, mas completas: o que acontece em uma tela aparece nas outras e continua lá depois de fechar o app.

## Decisões

| Decisão | Alternativas | Por quê |
|---|---|---|
| Um repositório SwiftData (`@ModelActor`) para o app, e o mesmo em memória para testes e previews | Mock em memória compartilhado; mock e SwiftData lado a lado | O mock compartilhado perde tudo ao fechar. Manter os dois duplica as regras do Pix |
| Dinheiro salvo em centavos inteiros | Salvar `Decimal` | O SQLite guarda decimais como ponto flutuante |
| Telas atualizam por um aviso de mudança do repositório (`changes()`) | Recarregar ao fechar cada tela | Funciona para qualquer tela, inclusive as que ainda não existem |
| `ObservableObject` + MVVM mantidos | Migrar para `@Observable` | O padrão atual atende e está documentado |
| Sem dependências externas | — | Tudo que o app precisa existe no SDK |

## Restrições

- iOS 17+, SwiftUI, textos em pt-BR, dados sempre fictícios.
- Views não têm regra de negócio e só acessam dados pelo ViewModel.
- `develop` recebe as features; `master` só recebe `release/*` e `hotfix/*`.

## Etapas (uma branch e um PR cada, em stack)

1. `feature/base-compartilhada`: persistência, repositório único, valor digitado em centavos.
2. `feature/navegacao`: abas Início, Extrato, Cartões e Crédito.
3. `feature/design-system`: cores claro/escuro, ícone, componentes, Home nova.
4. `feature/pix-completo`: chave, valor, revisão, biometria e comprovante.
5. `feature/extrato`: transações por dia e gastos por categoria.
6. `feature/cartoes`: cartão desenhado, limite e bloqueio.
7. `feature/qualidade`: acessibilidade, CI e documentação.

Fora do escopo por enquanto: widget e módulos em Swift Package.
