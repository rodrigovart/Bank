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
echo "$attempt" > .qa/attempts
out=".qa/explore-$attempt"
mkdir -p "$out" report/images

CI=1 xcodegen generate > /dev/null || exit 1
xcode=(-project Bank.xcodeproj -scheme Bank -destination "$DESTINATION" -derivedDataPath build)

if ! xcodebuild build-for-testing "${xcode[@]}" CODE_SIGNING_ALLOWED=NO > "$out/build.log" 2>&1; then
  echo "Não compilou:"
  grep -E "error:" "$out/build.log" | sort -u | head -20
  exit 1
fi

xcodebuild test-without-building "${xcode[@]}" -only-testing:BankUITests/ExplorationTests \
  -resultBundlePath "$out/result.xcresult" > "$out/test.log" 2>&1
python3 .github/scripts/qa-report.py "$out/result.xcresult" "$out" || { tail -20 "$out/test.log"; exit 1; }

for image in "$out"/images/*.jpg; do
  [ -e "$image" ] && mv "$image" "report/images/agente-$attempt-$(basename "$image")"
done
echo "Execução $attempt de $limit."
sed "s|{{IMAGES}}/|report/images/agente-$attempt-|g" "$out/report.md"
