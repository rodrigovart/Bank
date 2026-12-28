#!/bin/bash
# Cria a tag da versão no commit GITHUB_SHA. Se outra execução criar a mesma tag antes, tenta a seguinte.
set -euo pipefail
scripts=$(cd "$(dirname "$0")" && pwd)

for _ in 1 2 3 4 5; do
  git fetch --quiet --tags origin
  current=$(git tag --points-at "$GITHUB_SHA" --list 'v*')
  if [ -n "$current" ]; then
    echo "::notice::Este commit já tem a tag $current."
    exit 0
  fi
  version=$("$scripts/next-version.sh")
  if gh api "repos/$GITHUB_REPOSITORY/git/refs" -f ref="refs/tags/v$version" -f sha="$GITHUB_SHA" --silent; then
    echo "::notice::Tag v$version criada."
    grep -qF "MARKETING_VERSION: \"$version\"" project.yml ||
      echo "::warning::A versão do project.yml não subiu. Só a tag passou para v$version."
    exit 0
  fi
  sleep "${RETRY_DELAY:-3}"
done
echo "::error::Não foi possível criar a tag."
exit 1
