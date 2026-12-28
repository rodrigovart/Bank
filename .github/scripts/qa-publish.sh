#!/bin/bash
# Publica o relatório do QA no PR: atualiza o comentário anterior ou cria um.
# Uso: qa-publish.sh <pasta do relatório>. Recebe GH_TOKEN, REPO, PR, COMMIT e RESULT (o resultado
# do job de testes) pelo ambiente.
set -euo pipefail

report="$1"
marker="<!-- qa -->"
branch="qa-capturas"
run="${GITHUB_RUN_ID:-0}"
remote="${REMOTE:-https://x-access-token:${GH_TOKEN:-}@github.com/$REPO.git}"

# O GitHub não aceita imagem em comentário pela API. Elas ficam em uma branch à parte, com um único
# commit, para o repositório não crescer, e só com as capturas deste PR e dos 19 mais novos.
publish_images() {
  local images work previous commit
  images=$(cd "$1" && pwd)
  work=$(mktemp -d)
  git init -q "$work"
  cd "$work"
  git config user.name "github-actions[bot]"
  git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

  for _ in 1 2 3 4 5; do
    previous=""
    if git fetch -q --depth 1 "$remote" "$branch" 2> /dev/null; then
      previous=$(git rev-parse FETCH_HEAD)
      git read-tree -u --reset "$previous"
    fi
    rm -rf "pr-$PR"
    mkdir -p "pr-$PR/$run"
    cp "$images"/* "pr-$PR/$run/"
    # O PR atual fica sempre, mesmo que seja antigo.
    { ls -d pr-* | grep -vx "pr-$PR" || true; } | sort -t- -k2 -rn | tail -n +20 | while read -r old; do rm -rf "$old"; done
    git add -A
    commit=$(git commit-tree "$(git write-tree)" -m "Capturas de tela do QA")
    # Se outro PR publicou no meio, o push é recusado e a tentativa recomeça da versão nova.
    if git push -q --force-with-lease="refs/heads/$branch:$previous" "$remote" "$commit:refs/heads/$branch"; then
      return 0
    fi
    sleep 2
  done
  return 1
}

body=$(mktemp)
{
  echo "$marker"
  if [ -f "$report/report.md" ]; then
    cat "$report/report.md"
  elif [ "${RESULT:-}" = cancelled ]; then
    printf '## ⚠️ QA: os testes de interface não rodaram\n\nO GitHub não encontrou uma máquina macOS livre ou a execução foi interrompida. Não é um defeito do PR.\n\n'
  else
    printf '## ⚠️ QA: os testes de interface não rodaram\n\nA compilação ou a preparação falhou. O motivo está na execução.\n\n'
  fi
  echo "Commit ${COMMIT:0:7} · [ver a execução](https://github.com/$REPO/actions/runs/$run) · para rodar de novo, ponha a label \`qa\`."
} > "$body"

if [ -d "$report/images" ]; then
  if (publish_images "$report/images"); then
    sed -i.bak "s|{{IMAGES}}|https://raw.githubusercontent.com/$REPO/$branch/pr-$PR/$run|g" "$body"
  else
    echo "::warning::As capturas de tela não foram publicadas."
    sed -i.bak '/{{IMAGES}}/d' "$body"
  fi
fi

if [ -n "${DRY_RUN:-}" ]; then
  cat "$body"
  exit 0
fi

comment=$(gh api "repos/$REPO/issues/$PR/comments?per_page=100" \
  --jq "[.[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$marker\")))] | last | .id // empty")
if [ -n "$comment" ]; then
  gh api -X PATCH "repos/$REPO/issues/comments/$comment" -F body=@"$body" --jq .html_url
else
  gh api "repos/$REPO/issues/$PR/comments" -F body=@"$body" --jq .html_url
fi
