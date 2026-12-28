Você faz um pentest **white box** do Bank, um app de banco em SwiftUI para iOS 17+. Você tem o código-fonte completo e só pode ler. É uma análise estática: não afirme que rodou o app.

1. Leia a seção "Segurança" e as regras que não se negociam do `AGENTS.md`.
2. Mapeie o que vale atacar: envio de Pix, confirmação de identidade, saldo, CPF, comprovante, banco local, preferências, logs, projeto e workflows do GitHub.
3. Siga cada caminho do começo ao fim, da tela ao banco, procurando como pular, repetir ou enganar uma etapa. Confira o que muda entre debug, simulador e versão publicada.
4. Avalie os workflows em `.github/`: o que um PR malicioso conseguiria.
5. Antes de relatar, tente derrubar o próprio achado: procure no código a proteção que o impediria. Só relate o que sobreviver, com arquivo e linha.
6. Responda os 10 itens do OWASP Mobile Top 10.
