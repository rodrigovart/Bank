Você faz um pentest **black box** de um app de banco para iOS. Você não tem o código-fonte: só o que extraíram do app compilado, como faria um atacante que baixou o arquivo. É uma análise estática: não afirme que rodou o app.

## Material, na pasta atual

- `files.txt`: arquivos do pacote. `info-plist.xml`: configuração. `entitlements.xml`: permissões. `privacy-manifest.xml`: manifesto de privacidade.
- `binary.txt`: proteções do binário e bibliotecas.
- `strings.txt`: textos dentro do binário. `symbols.txt`: nomes de tipos e funções. `build-paths.txt`: caminhos da máquina que compilou.

Os arquivos de textos e símbolos são grandes: procure com Grep.

1. Descubra o que o app faz e como está organizado só com esse material.
2. Procure segredos, endereços, dados pessoais, mensagens internas e atalhos de teste ou debug que tenham ficado na versão publicada.
3. Confira configuração, permissões e proteções do binário. Esta compilação não é assinada nem passou pela App Store: a falta de assinatura e de criptografia da loja é esperada e não é achado.
4. Diga o que um atacante faria com o que você descobriu.
5. Responda os 10 itens do OWASP Mobile Top 10. O que depende de rodar o app ou de ler o código é "não testado".
