#!/bin/bash
# Roda o teste que o agente de QA escreveu em BankUITests/Exploration e mostra o resultado.
# As capturas vão para report/images, com o número da tentativa no nome.
set -uo pipefail
# O teste é código escrito na hora: não precisa de nenhum segredo.
unset CLAUDE_CODE_OAUTH_TOKEN GH_TOKEN

limit=6
attempt=$(($(cat .qa/attempts 2> /dev/null || echo 0) + 1))
if [ "$attempt" -gt "$limit" ]; then
  echo "Limite de $limit execuções atingido. Conclua com o que já viu."
  exit 1
fi
# Erro de compilação ou código recusado não gasta uma execução, mas também tem limite.
calls=$(($(cat .qa/calls 2> /dev/null || echo 0) + 1))
echo "$calls" > .qa/calls
if [ "$calls" -gt $((limit * 3)) ]; then
  echo "Muitas tentativas sem rodar. Conclua com o que já viu."
  exit 1
fi
out=".qa/explore-$attempt"
mkdir -p "$out" report/images

# O agente lê o texto do PR, que pode tentar enganá-lo. Um teste de tela não precisa de processos,
# arquivos nem rede, então quem usa isso não roda. É uma barreira a mais, não uma garantia: o
# que protege de verdade é só PRs do próprio repositório receberem o segredo.
blocked='posix_spawn|popen|system\(|dlopen|dlsym|sysctl|proc_|getenv|ProcessInfo|FileManager|FileHandle|fopen|contentsOf|InputStream|environ|(^|[^.[:alnum:]_])(open|openat|read|pread)\(|URLSession|URLRequest|NWConnection|CFStream|socket\(|NSClassFromString|NSSelectorFromString|@_silgen_name|import +(Network|ObjectiveC)|Darwin'
if grep -nE "$blocked" -r BankUITests/Exploration; then
  echo "O teste de exploração usa algo que um teste de tela não precisa. Tire essas linhas."
  exit 1
fi

CI=1 xcodegen generate > /dev/null || exit 1
xcode=(-project Bank.xcodeproj -scheme Bank -destination "$DESTINATION" -derivedDataPath build)

if ! xcodebuild build-for-testing "${xcode[@]}" CODE_SIGNING_ALLOWED=NO > "$out/build.log" 2>&1; then
  echo "Não compilou:"
  grep -E "error:" "$out/build.log" | sort -u | head -20
  exit 1
fi

echo "$attempt" > .qa/attempts
xcodebuild test-without-building "${xcode[@]}" -only-testing:BankUITests/ExplorationTests \
  -resultBundlePath "$out/result.xcresult" > "$out/test.log" 2>&1
python3 .github/scripts/qa-report.py "$out/result.xcresult" "$out" || { tail -20 "$out/test.log"; exit 1; }

for image in "$out"/images/*.jpg; do
  [ -e "$image" ] && mv "$image" "report/images/agente-$attempt-$(basename "$image")"
done
echo "Execução $attempt de $limit."
sed "s|{{IMAGES}}/|report/images/agente-$attempt-|g" "$out/report.md"
