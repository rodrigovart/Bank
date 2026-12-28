#!/bin/bash
# Roda um agente que só lê a pasta atual e responde no formato pedido.
# Uso: run-agent.sh <prompt> <schema> <saída.json>. Recebe CLAUDE_CODE_OAUTH_TOKEN pelo ambiente.
# Com PROBE=1, ele também escreve ataques em Tests/ e roda o probe.sh. Nada além disso.
set -euo pipefail
# Os scripts de instalação dos pacotes herdariam o segredo.
command -v claude > /dev/null ||
  env -u CLAUDE_CODE_OAUTH_TOKEN npm install --global --silent @anthropic-ai/claude-code@2.1.352

tools=(--tools "Read,Glob,Grep")
turns=80
if [ -n "${PROBE:-}" ]; then
  tools=(--tools "Read,Glob,Grep,Write,Edit,Bash" --allowedTools "Edit(./Tests/**),Bash(./probe.sh),Bash(./probe.sh --fresh)")
  turns=120
fi

raw=$(mktemp)
ask() {
  # Com `dontAsk`, ler fora da pasta atual, escrever e rodar comandos são negados.
  claude --print --output-format json --json-schema "$(cat "$2")" \
    --max-turns "$turns" --permission-mode dontAsk --setting-sources user --strict-mcp-config \
    "${tools[@]}" < "$1" > "$raw" || true
  # Só números no log, que é público.
  jq -c '{subtype, is_error, num_turns, duration_ms, denied: [.permission_denials[]?.tool_name]}' "$raw" || true
}

ask "$1" "$2"
if [ -n "${PROBE:-}" ] && [ ! -f .attempts ]; then
  echo "O agente respondeu sem atacar o app. Nova tentativa."
  ask "$1" "$2"
  # Uma resposta sem ataque não vale como análise: a conferência avisa que ela faltou.
  [ -f .attempts ] || { echo "::error::O agente não atacou o app."; exit 1; }
fi
jq -e '.structured_output' "$raw" > "$3" || { echo "::error::O agente não terminou a análise."; rm -f "$3"; exit 1; }
