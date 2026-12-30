# BankNetwork

Faz as chamadas do app ao [Bank-BFF](https://github.com/rodrigovart/Bank-BFF). É pequeno de propósito: usa só o `URLSession` do sistema e faz apenas o que o Bank precisa.

- Chama uma rota como se fosse uma função e devolve o tipo pedido
- Põe a chave do aparelho em cada chamada
- Transforma toda falha em um `FetchError`, com uma frase que pode ir para a tela
- Não guarda nada no aparelho: nem resposta, nem cookie

O pacote não conhece as telas nem os modelos do app, e o app não usa `URLSession` fora dele.

## Começo rápido

```swift
import BankNetwork

let fetch = try Fetch(baseURL: server) { try await keychain.deviceKey() }

let home: Home = try await fetch("/v1/home")
```

O endereço precisa ser `https`. Em uma compilação de depuração, `http://localhost` e `http://127.0.0.1` também valem, para usar o BFF ligado no Mac.

A closure diz de onde vem a chave. Ela é chamada a cada pedido, então uma chave trocada ou apagada vale na hora. Devolver `nil` quer dizer que o aparelho não foi pareado: a chamada falha com `notPaired` sem sair do iPhone.

## Receitas

### Ler

O tipo da variável diz como a resposta é lida.

```swift
struct Statement: Decodable {
    let month: String
    let days: [Day]
}

let statement: Statement = try await fetch("/v1/statement") {
    $0.query = ["month": "2026-12"]
}
```

### Gravar

Sem um tipo pedido, a resposta é ignorada. As mudanças do BFF não devolvem conteúdo.

```swift
try await fetch("/v1/categories") {
    $0.method = .post
    $0.body = NewCategory(id: UUID(), name: "Bichos", symbol: "pets", monthlyLimitCents: nil)
}

try await fetch("/v1/transactions/\(id)") { $0.method = .delete }
```

> O `JSONEncoder` do Swift omite um campo opcional vazio, e o BFF exige todos. Para mandar `null`, o tipo escreve o `encode(to:)` e usa `encode`, e não `encodeIfPresent`.

### Buscar por um texto

O endereço de uma chamada fica nos logs do servidor. O que a pessoa digita vai no corpo, nunca em `query`.

```swift
let found: SearchResult = try await fetch("/v1/statement/search") {
    $0.method = .post
    $0.body = ["text": "farmácia"]
}
```

### Parear o aparelho

É a única chamada sem chave, porque é ela que a busca.

```swift
let paired: Paired = try await fetch("/v1/devices") {
    $0.method = .post
    $0.sendsDeviceKey = false
    $0.body = ["code": code, "name": "iPhone"]
}
```

### Mostrar uma falha

```swift
do {
    overview = try await fetch("/v1/home")
} catch is CancellationError {
    // A tela saiu de cena: não há erro para mostrar.
} catch FetchError.notPaired {
    // Leva para a tela de pareamento.
} catch {
    errorMessage = error.localizedDescription
}
```

## Opções de uma chamada

| Opção | Sem dizer nada | Para quê |
|---|---|---|
| `method` | `.get` | `.post`, `.put` e `.delete` |
| `query` | vazio | O que vai depois do `?` |
| `body` | nenhum | Qualquer `Encodable`, enviado como JSON |
| `sendsDeviceKey` | `true` | Só o pareamento desliga |

## Erros

| Caso | Quando | O que a tela faz |
|---|---|---|
| `offline` | O iPhone está sem internet | Avisa e oferece "Tentar de novo" |
| `unreachable` | O servidor não respondeu a tempo ou a conexão caiu | Oferece "Tentar de novo" |
| `unavailable` | O servidor respondeu que não consegue agora (5xx) | Oferece "Tentar de novo" |
| `notPaired` | Sem chave, ou chave recusada (401) | Leva para o pareamento |
| `refused` | O pedido não foi aceito (404, 409, 422) | Mostra a mensagem do servidor |
| `tooManyCalls` | Muitas chamadas seguidas (429) | Pede para esperar |
| `invalidRequest` | O pedido saiu errado do app (outros 4xx) | Sugere atualizar o app |
| `invalidResponse` | A resposta não é a que o app conhece | Sugere atualizar o app |
| `unsafeAddress` | O endereço não é `https` | Não chega à tela: aparece ao criar o `Fetch` |

`localizedDescription` já traz a frase pronta. Nenhum erro guarda a chave nem o conteúdo da resposta. `invalidResponse` diz em que campo a leitura parou, e nunca o valor.

Duas exceções não viram `FetchError`: o cancelamento, que chega como `CancellationError`, e o erro da closure da chave, que chega como veio, como um Face ID recusado.

### Repetir uma mudança

Em `unreachable` e `unavailable`, a mudança pode ter sido gravada sem a resposta chegar. O pacote não repete sozinho. Ao repetir:

- Quem cria usa **o mesmo `id`** da primeira vez. O servidor reconhece e não grava de novo.
- Quem apaga pode receber `refused` com o status 404. Quer dizer que já tinha saído.

## Datas e dinheiro

- Um instante (`2026-12-29T09:00:00.000Z`) é lido como `Date`.
- Dia (`2026-12-29`) e mês (`2026-12`) são lidos como texto. Eles não têm hora nem fuso, e virar `Date` cedo demais muda o dia de quem está em outro fuso.
- Dinheiro vem em centavos inteiros, nos campos que terminam em `Cents`. Leia como `Int`.

## Testar quem usa

`transport` é quem leva a chamada. No teste, uma closure responde no lugar do servidor:

```swift
let fetch = try Fetch(
    baseURL: url,
    transport: { request in
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data(#"{"month": "2026-12"}"#.utf8), response)
    },
    deviceKey: { "chave-falsa" }
)
```

Para simular a falta de internet, a closure lança `URLError(.notConnectedToInternet)`.

## Decisões

| Decisão | Motivo |
|---|---|
| Pacote próprio, e não uma biblioteca | O app fala com um servidor só. O código que carrega a chave dos dados é curto o bastante para ser lido inteiro |
| Dentro do repo do Bank | Só o app usa, e uma mudança no contrato entra no mesmo PR que a tela |
| Sem cópia das respostas | O app não deixa dado financeiro no aparelho. O BFF também manda `no-store` |
| Não segue redirecionamento | A chave iria para um endereço que ninguém conferiu |
| Não repete sozinho | Só a tela sabe se a pessoa ainda quer aquilo |
| Desiste em 30 segundos | O servidor dorme quando ninguém usa, e a primeira chamada demora mais |

## Arquivos

```
Sources/BankNetwork/
├── Fetch.swift              # A chamada: monta o pedido e lê a resposta
├── FetchOptions.swift       # Método, query, corpo e chave
├── FetchError.swift         # As falhas e as frases
├── LiveTransport.swift      # O URLSession que não guarda nada
└── JSONDecoder+Bank.swift   # Datas, e onde a leitura falhou
```

Tudo o que é público tem documentação no código. No Xcode, segure `Option` e clique no nome, ou use *Product > Build Documentation*.

## Rodar os testes

Eles rodam no Mac, sem simulador, e também fazem parte do scheme **Bank**:

```bash
cd Packages/BankNetwork
swift test
```

Se aparecer `no such module 'XCTest'`, o terminal está usando as ferramentas de linha de comando. Aponte para o Xcode: `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
