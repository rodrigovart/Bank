# BankText: um componente para os textos

Desenho aprovado em 28/12/2026. O passo a passo está no [plano](2026-12-28-bank-text.md).

## Por quê

O Bank-DesignSystem já define os textos com o modificador `textRole(_:)`, mas ele deixa duas brechas:

- **Faltam papéis.** A fonte é escrita à mão em 7 pontos do app e em 11 do próprio pacote.
- **A cor depende da ordem.** Em `detail` e `caption`, um `foregroundStyle` depois do `textRole` é ignorado sem aviso.

## Objetivo

Todo texto simples passa por um componente, que recebe o papel e, se precisar, a cor:

```swift
BankText("Qual é o valor?", .title)
BankText("R$ 80,00", .value, color: .income)
```

- **Pronto quando:** app e catálogo usam `BankText`, `textRole` não existe mais, e as capturas do QA não mostram mudança causada pela troca.
- **Fora do escopo:** cor nova, tamanho novo e mudança de aparência.
- **O que seria um fracasso:** dois jeitos públicos de estilizar um texto.

## Alternativas

| Alternativa | O que se ganha e o que se perde |
|---|---|
| **Componente `BankText` (escolhida por Rodrigo)** | A cor é um parâmetro e a ordem deixa de importar. Não entra onde o sistema ou um estilo de botão controla o texto |
| Completar o `textRole` | Não quebra a API, mas a brecha da ordem continua disponível |
| Componente e `textRole` públicos | Não quebra nada, mas deixa dois jeitos de fazer o mesmo |

## Papéis

| Papel | Fonte | Cor padrão | Comportamento |
|---|---|---|---|
| `amount` | `largeTitle` negrito | de quem está em volta | Uma linha, encolhe até 0,4 |
| `title` | `title2` negrito | de quem está em volta | Título para o VoiceOver |
| `heading` | `headline` | de quem está em volta | Título para o VoiceOver |
| `body` | `body` | de quem está em volta | |
| `label` (novo) | `subheadline` médio | de quem está em volta | |
| `value` (novo) | `subheadline` seminegrito, números alinhados | de quem está em volta | Uma linha, encolhe até 0,4 |
| `detail` | `subheadline` | `textSecondary` | |
| `caption` | `footnote` | `textSecondary` | |
| `note` (novo) | `caption` médio, números alinhados | de quem está em volta | |

A cor passada em `color` vence a cor padrão e a de quem está em volta. O texto é uma `String` mostrada como veio, sem Markdown.

## Onde o componente não entra

- **Botões, `InlineError` e `StatusTag`:** usam a fonte do papel por dentro do pacote (`TextRole.font`, interno).
- **Campo de texto:** o `InputField` mantém a `title3`.
- **`Picker`, abas, cabeçalhos de lista e `ContentUnavailableView`:** o sistema controla o estilo.
- **Marca e número no `CardFace`, e eixo do gráfico no `SpendingView`:** fonte própria.
- **Seção "Últimos 30 dias" no `StatementView`:** a fonte vale para a seção inteira, inclusive o cabeçalho. Trocá-la poderia mudar a aparência.

## Entrega

1. PR no Bank-DesignSystem, para a `develop`.
2. Release 0.4.0. Tirar o `textRole` quebra a API, e antes da 1.0.0 isso sobe o número do meio.
3. PR no Bank, para a `develop`, com o novo commit no `project.yml`. Entre a 0.3.0, usada hoje, e a 0.3.2 não houve mudança em `Sources/`.

## Decisões deixadas para quem implementa

A organização interna do `BankText`, desde que a API e a tabela acima sejam respeitadas. O `Paragraph` continua público e com a mesma API.
