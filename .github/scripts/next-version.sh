#!/bin/bash
# Imprime a próxima versão: a do project.yml, se for maior que a última tag.
# Senão, a última tag com o número final aumentado em 1.
set -euo pipefail

app=$(sed -nE 's/^ *MARKETING_VERSION: *"?([0-9]+\.[0-9]+\.[0-9]+)"? *$/\1/p' project.yml | head -n 1)
[ -n "$app" ] || { echo "MARKETING_VERSION não está no formato 1.2.3" >&2; exit 1; }

last=$(git tag --list 'v*' --sort=-v:refname | sed -nE 's/^v([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' | sed -n 1p)
[ -n "$last" ] || { echo "$app"; exit; }

IFS=. read -r a1 a2 a3 <<< "$app"
IFS=. read -r l1 l2 l3 <<< "$last"
if (( a1 > l1 || (a1 == l1 && (a2 > l2 || (a2 == l2 && a3 > l3))) )); then
  echo "$app"
else
  echo "$l1.$l2.$((l3 + 1))"
fi
