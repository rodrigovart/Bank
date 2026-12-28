## Como atacar

- O app já está pronto para ser instalado em um simulador, com dados fictícios e uma digital cadastrada.
- Escreva o ataque em `Tests/ProbeTests.swift`, com `final class ProbeTests: ProbeCase` e um método `test...` por ataque. Leia antes `Support/ProbeCase.swift`: ele abre o app, responde à biometria, manda o app para segundo plano e fotografa a tela.
- Rode com `./probe.sh`, escrito assim, sem `cd`, caminho completo, pipe ou outro comando junto: qualquer variação é negada, e não significa que você não pode atacar. Para ver arquivos, use Read, Glob e Grep. Os dados do app continuam de uma execução para a outra. Com `./probe.sh --fresh`, ele é reinstalado. São no máximo 6 execuções: ponha vários ataques em cada uma, mas não mais de 5 minutos no total. Um teste que passa de 3 minutos é interrompido.
- Se não souber o nome de um elemento, escreva um teste que faça `print(app.debugDescription)` e leia o `test.log`.
- Os textos do app usam espaço que não quebra entre `R$` e o número (`\u{00a0}`).

Cada execução guarda em `evidence/<número>/`:

- `report.md` e `images/`: resultado e capturas. Abra as imagens com Read.
- `snapshot-*.png`: miniaturas que o iOS gravou para o seletor de apps.
- `files.txt`, `database.txt`, `preferences.txt`, `clipboard.txt`: o que ficou no aparelho.
- `log.txt`: log do app. É grande, procure com Grep. `connections.txt`: conexões de rede vistas durante o ataque.

## O que tentar

1. **Pix sem autorização:** recusar a digital, cancelar, sair do app com o pedido aberto e voltar, tentar de novo depois da recusa.
2. **Regra de negócio:** tocar duas vezes em enviar, valor zero, enorme ou maior que o saldo, voltar e mudar a chave ou o valor depois da revisão.
3. **Entrada:** chave inválida, enorme, com caracteres estranhos ou parecidos com outros.
4. **Dados expostos:** saldo, conta e CPF em tela, na miniatura, no comprovante, no banco, nas preferências, no log e na área de transferência, também com os valores ocultos.
5. **Rede:** alguma conexão que não deveria existir.

## Antes de relatar

- Só é achado o que você viu acontecer. Em `evidence`, cite a execução e o arquivo que provam.
- Reproduza o que envolve dinheiro ou autorização. Confirme que o erro não é do seu teste.
- Arquivo do app só é lido com o aparelho desbloqueado e comprometido, ou por um backup. Considere isso na gravidade.
- Limite do simulador, como a falta de código do aparelho, não é defeito do app.
- Em `top10`, o que você não exercitou rodando o app é "não testado".
- O ataque só mexe na tela. O script recusa código que acessa processos, arquivos ou rede.

