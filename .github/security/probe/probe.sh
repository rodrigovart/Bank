#!/bin/bash
# Roda o ataque escrito em Tests/ no app instalado e junta o que sobrou no aparelho em evidence/.
# Uso: ./probe.sh [--fresh]. Com --fresh, o app é reinstalado e começa sem dados.
# Recebe SIMULATOR e PROBE_APP (o .app compilado) pelo ambiente.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
# O ataque é código escrito na hora: não precisa de nenhum segredo.
unset CLAUDE_CODE_OAUTH_TOKEN GH_TOKEN
app_id=com.rodrigovart.Bank

limit=6
attempt=$(($(cat .attempts 2> /dev/null || echo 0) + 1))
if [ "$attempt" -gt "$limit" ]; then
  echo "Limite de $limit execuções atingido. Conclua com o que já viu."
  exit 1
fi
# Erro de compilação ou código recusado não gasta uma execução, mas também tem limite.
calls=$(($(cat .calls 2> /dev/null || echo 0) + 1))
echo "$calls" > .calls
if [ "$calls" -gt $((limit * 3)) ]; then
  echo "Muitas tentativas sem rodar. Conclua com o que já viu."
  exit 1
fi
out="evidence/$attempt"
mkdir -p "$out"

# Um teste de tela não precisa de processos, arquivos nem rede. Barreira a mais, não uma garantia.
blocked='posix_spawn|popen|system\(|dlopen|dlsym|sysctl|proc_|getenv|ProcessInfo|FileManager|FileHandle|fopen|contentsOf|InputStream|environ|(^|[^.[:alnum:]_])(open|openat|read|pread)\(|URLSession|URLRequest|NWConnection|CFStream|socket\(|NSClassFromString|NSSelectorFromString|@_silgen_name|import +(Network|ObjectiveC)|Darwin'
if grep -nE "$blocked" -r Tests; then
  echo "O ataque usa algo que um teste de tela não precisa. Tire essas linhas."
  exit 1
fi

if ! { CI=1 xcodegen generate && xcodebuild build-for-testing -project Probe.xcodeproj -scheme Probe \
  -destination "id=$SIMULATOR" -derivedDataPath build CODE_SIGNING_ALLOWED=NO; } > "$out/build.log" 2>&1; then
  echo "Não compilou:"
  grep -E "error:" "$out/build.log" | sort -u | head -20
  exit 1
fi

echo "$attempt" > .attempts

# `-b` liga o simulador se ele estiver desligado.
xcrun simctl bootstatus "$SIMULATOR" -b > /dev/null || exit 1
if [ "$attempt" = 1 ] || [ "${1:-}" = --fresh ]; then
  xcrun simctl uninstall "$SIMULATOR" "$app_id" 2> /dev/null
fi
xcrun simctl install "$SIMULATOR" "$PROBE_APP" || exit 1
# Cadastra uma digital, como no aparelho de um cliente.
xcrun simctl spawn "$SIMULATOR" notifyutil -s com.apple.BiometricKit.enrollmentChanged 1
xcrun simctl spawn "$SIMULATOR" notifyutil -p com.apple.BiometricKit.enrollmentChanged > /dev/null

# Anota as conexões do app enquanto o ataque roda.
: > "$out/connections.raw"
while sleep 0.5; do
  pid=$(xcrun simctl spawn "$SIMULATOR" launchctl list | awk -v id="$app_id" 'index($3, id) && $1 != "-" {print $1; exit}')
  [ -n "$pid" ] && { echo "observado"; lsof -nP -a -p "$pid" -i | tail -n +2 | awk '{print $8, $9}'; } >> "$out/connections.raw"
done 2> /dev/null &
watcher=$!
start=$(date '+%Y-%m-%d %H:%M:%S')
xcodebuild test-without-building -project Probe.xcodeproj -scheme Probe \
  -destination "id=$SIMULATOR" -derivedDataPath build \
  -test-timeouts-enabled YES -maximum-test-execution-time-allowance 180 -resultBundlePath "$out/result.xcresult" > "$out/test.log" 2>&1
kill "$watcher"
wait "$watcher" 2> /dev/null

{
  echo "Verificações com o app aberto: $(grep -c '^observado$' "$out/connections.raw")"
  grep -v '^observado$' "$out/connections.raw" | sort -u | grep . || echo "Nenhuma conexão vista."
} > "$out/connections.txt"
xcrun simctl spawn "$SIMULATOR" log show --start "$start" --style compact --info --debug \
  --predicate 'process == "Bank" AND NOT subsystem BEGINSWITH "com.apple.dt.xctest"' > "$out/log.txt" 2> /dev/null
xcrun simctl pbpaste "$SIMULATOR" > "$out/clipboard.txt" 2> /dev/null

# O que um atacante com acesso aos arquivos do app encontraria.
data=$(xcrun simctl get_app_container "$SIMULATOR" "$app_id" data)
(cd "$data" && find . -type f -exec stat -f '%z %N' {} + | sort -k2) > "$out/files.txt"
for file in "$data"/Library/Preferences/*.plist; do
  [ -e "$file" ] && plutil -convert xml1 -o - "$file"
done > "$out/preferences.txt"
find "$data" \( -name '*.store' -o -name '*.sqlite' \) | while read -r store; do
  # A cópia leva junto o que ainda está no arquivo -wal.
  cp "$store" "$out/copy.db"; [ -e "$store-wal" ] && cp "$store-wal" "$out/copy.db-wal"
  echo "== ${store#"$data"/}"
  sqlite3 "$out/copy.db" .dump
  rm -f "$out"/copy.db*
done > "$out/database.txt"
snapshot=0
find "$data/Library/SplashBoard" -name '*.ktx' 2> /dev/null | while read -r image; do
  snapshot=$((snapshot + 1))
  sips -s format png "$image" --out "$out/snapshot-$snapshot.png" > /dev/null 2>&1
done

python3 "${QA_REPORT:-./qa-report.py}" "$out/result.xcresult" "$out" || { tail -20 "$out/test.log"; exit 1; }
echo "Execução $attempt de $limit. Evidências em $out:"
ls "$out" "$out/images" 2> /dev/null
sed "s|{{IMAGES}}/|$out/images/|g" "$out/report.md"
