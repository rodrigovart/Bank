#!/bin/bash
# Extrai do app compilado o que qualquer pessoa com o arquivo conseguiria ver, sem o código-fonte.
# Uso: inspect-app.sh <Bank.app> <pasta de saída>. Precisa de macOS com Xcode.
set -euo pipefail
app="$1"
out="$2"
name=$(basename "$app" .app)
binary="$app/$name"
mkdir -p "$out"

(cd "$app" && find . -type f -exec stat -f '%z %N' {} + | sort -k2) > "$out/files.txt"
plutil -convert xml1 -o "$out/info-plist.xml" "$app/Info.plist"
find "$app" -name '*.xcprivacy' -exec plutil -convert xml1 -o - {} \; > "$out/privacy-manifest.xml"
[ -s "$out/privacy-manifest.xml" ] || echo "O app não tem manifesto de privacidade." > "$out/privacy-manifest.xml"
codesign -d --entitlements :- "$app" > "$out/entitlements.xml" 2> /dev/null || echo "Sem assinatura nesta compilação." > "$out/entitlements.xml"

# Os três sinais clássicos de proteção do binário, e o que ele carrega.
{
  echo "== Cabeçalho (procure PIE)"
  otool -hv "$binary"
  echo "== Canário de pilha"
  nm -u "$binary" 2> /dev/null | grep -E 'stack_chk' || echo "não encontrado"
  echo "== Criptografia da App Store (cryptid)"
  otool -l "$binary" | grep -A4 LC_ENCRYPTION_INFO || echo "ausente, como esperado fora da App Store"
  echo "== Bibliotecas"
  otool -L "$binary"
} > "$out/binary.txt"
strings -a -n 6 "$binary" | sort -u > "$out/strings.txt"
nm "$binary" 2> /dev/null | xcrun swift-demangle --simplified | sort -u > "$out/symbols.txt" || true
grep -E '/Users/|/home/' "$out/strings.txt" > "$out/build-paths.txt" || echo "Nenhum caminho de máquina no binário." > "$out/build-paths.txt"
