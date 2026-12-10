#!/usr/bin/env bash
# Testes da lógica pura de claude-status.sh. Uso: bash scripts/claude-status.test.sh
set -euo pipefail

# shellcheck source=scripts/claude-status.sh
source "$(dirname "${BASH_SOURCE[0]}")/claude-status.sh"

failures=0

assert_equals() {
  local description=$1 expected=$2 actual=$3
  if [[ "$expected" == "$actual" ]]; then
    printf 'ok   %s\n' "$description"
  else
    printf 'FAIL %s: esperado [%s], obtido [%s]\n' "$description" "$expected" "$actual"
    failures=$((failures + 1))
  fi
}

assert_equals "janela sem estados fica vazia" "" \
  "$(printf '\n\n' | pick_window_state)"
assert_equals "janela só com working" "working" \
  "$(printf 'working\n\n' | pick_window_state)"
assert_equals "done vence working" "done" \
  "$(printf 'working\ndone\n' | pick_window_state)"
assert_equals "waiting vence done e working" "waiting" \
  "$(printf 'done\nworking\nwaiting\n' | pick_window_state)"

assert_equals "próximo: nenhum candidato" "" \
  "$(printf '%%1 working\n%%2 \n' | pick_next_pane '%1')"
assert_equals "próximo: waiting antes de done" "%3" \
  "$(printf '%%1 \n%%2 done\n%%3 waiting\n' | pick_next_pane '%1')"
assert_equals "próximo: done quando não há waiting" "%2" \
  "$(printf '%%1 \n%%2 done\n%%4 done\n' | pick_next_pane '%1')"
assert_equals "próximo: ignora o pane atual" "%5" \
  "$(printf '%%1 waiting\n%%5 waiting\n' | pick_next_pane '%1')"
assert_equals "próximo: pane atual é o único candidato" "" \
  "$(printf '%%1 waiting\n' | pick_next_pane '%1')"

if ((failures > 0)); then
  printf '%d teste(s) falharam\n' "$failures"
  exit 1
fi
printf 'todos os testes passaram\n'
