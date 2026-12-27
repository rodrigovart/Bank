#!/bin/bash
# Avisa quando um PR foge do gitflow. Nunca falha: o merge é decisão de quem mantém o projeto.
# Recebe HEAD, BASE, TITLE e BODY pelo ambiente.
set -uo pipefail

ok=true
warn() { ok=false; echo "::warning title=Gitflow::$1"; }

case "$BASE:$HEAD" in
  master:release/*|master:hotfix/*) ;;
  develop:feature/*|develop:bugfix/*|develop:release/*|develop:hotfix/*|develop:master) ;;
  master:*) warn "A master recebe release/* e hotfix/*." ;;
  develop:*) warn "A develop recebe feature/*, bugfix/*, release/* e hotfix/*." ;;
esac

[[ "$TITLE" =~ ^(feature|bugfix|hotfix|release):\ .+ ]] ||
  warn "O título começa com feature:, bugfix:, hotfix: ou release:, como em 'feature: Adiciona a tela de Ajustes'."

awk '/^## /{inside = /Tipo de mudança/} inside' <<< "$BODY" | grep -qiE '^ *[-*] \[x\]' ||
  warn "Marque o tipo de mudança na descrição do PR."

$ok && echo "Tudo certo com o gitflow."
exit 0
