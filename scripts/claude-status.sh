#!/usr/bin/env bash
# Estado dos agents do Claude Code no tmux. Chamado pelos hooks do Claude Code
# (claude/hooks.json) e pelos hooks/atalho do tmux (claude.tmux).
#
#   claude-status.sh set <working|waiting|done|clear>
#   claude-status.sh seen <pane_id>
#   claude-status.sh next
set -euo pipefail

# Estado por pane e agregado por janela usam nomes diferentes: no
# window-status-format o lookup de #{@claude_state} passa pelo pane ativo
# antes da janela, e o pane ativo esconderia o agregado.
readonly PANE_OPTION='@claude_pane_state'
readonly WINDOW_OPTION='@claude_state'
readonly NOTIFY_TITLE='Claude Code'
readonly OSC_START=$'\033]99;'
readonly OSC_END=$'\033\\'

pick_window_state() {
  local state has_done='' has_working=''
  while IFS= read -r state; do
    case "$state" in
      waiting) printf 'waiting\n'; return 0 ;;
      done) has_done=1 ;;
      working) has_working=1 ;;
    esac
  done
  if [[ -n "$has_done" ]]; then
    printf 'done\n'
  elif [[ -n "$has_working" ]]; then
    printf 'working\n'
  fi
}

pick_next_pane() {
  local current_pane=$1 pane_id state first_done=''
  while read -r pane_id state; do
    if [[ "$pane_id" == "$current_pane" ]]; then
      continue
    fi
    if [[ "$state" == 'waiting' ]]; then
      printf '%s\n' "$pane_id"
      return 0
    fi
    if [[ "$state" == 'done' && -z "$first_done" ]]; then
      first_done=$pane_id
    fi
  done
  if [[ -n "$first_done" ]]; then
    printf '%s\n' "$first_done"
  fi
}

pane_state() {
  tmux display-message -p -t "$1" "#{$PANE_OPTION}"
}

write_pane_state() {
  local pane=$1 state=$2
  if [[ "$state" == 'clear' ]]; then
    tmux set-option -p -u -t "$pane" "$PANE_OPTION"
  else
    tmux set-option -p -t "$pane" "$PANE_OPTION" "$state"
  fi
}

refresh_window_state() {
  local window state
  window=$(tmux display-message -p -t "$1" '#{window_id}')
  state=$(tmux list-panes -t "$window" -F "#{$PANE_OPTION}" | pick_window_state)
  if [[ -z "$state" ]]; then
    tmux set-option -w -u -t "$window" "$WINDOW_OPTION"
  else
    tmux set-option -w -t "$window" "$WINDOW_OPTION" "$state"
  fi
}

hook_message() {
  local state=$1 hook_input=$2 message=''
  if [[ "$state" == 'done' ]]; then
    printf 'Terminou\n'
    return 0
  fi
  if [[ -n "$hook_input" ]] && command -v jq >/dev/null 2>&1; then
    message=$(jq -r 'if .hook_event_name == "PreToolUse" then "Tem uma pergunta para você" else (.message // "") end' \
      <<<"$hook_input" 2>/dev/null || true)
  fi
  printf '%s\n' "${message:-Precisa de você}"
}

strip_control_chars() {
  LC_ALL=C tr -d '\000-\037\177'
}

# Protocolo de notificação do kitty (OSC 99): https://sw.kovidgoyal.net/kitty/desktop-notifications/
write_kitty_notification() {
  local tty=$1 occasion=$2 title=$3 body=$4 id
  id="claude$$"
  title=$(printf '%s' "$title" | strip_control_chars)
  body=$(printf '%s' "$body" | strip_control_chars)
  {
    printf '%si=%s:d=0:o=%s;%s%s' "$OSC_START" "$id" "$occasion" "$title" "$OSC_END"
    printf '%si=%s:d=1:p=body;%s%s' "$OSC_START" "$id" "$body" "$OSC_END"
  } >"$tty"
}

send_system_notification() {
  local title=$1 body=$2
  if command -v osascript >/dev/null 2>&1; then
    osascript -e 'on run argv' \
      -e 'display notification (item 2 of argv) with title (item 1 of argv)' \
      -e 'end run' "$title" "$body"
  elif command -v notify-send >/dev/null 2>&1; then
    notify-send "$title" "$body"
  fi
}

# O hook roda num shell filho do claude; sobe alguns níveis até achar um
# processo com terminal de controle.
claude_tty() {
  local pid=$PPID tty _
  for _ in 1 2 3; do
    tty=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
    if [[ -n "$tty" && "$tty" != '?' && "$tty" != '??' ]]; then
      printf '/dev/%s\n' "$tty"
      return 0
    fi
    pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
    if [[ -z "$pid" || "$pid" -le 1 ]]; then
      return 0
    fi
  done
}

most_recent_client_tty() {
  tmux list-clients -F '#{client_activity} #{client_tty}' | sort -rn | head -n 1 | cut -d ' ' -f 2
}

pane_is_visible() {
  local flags
  flags=$(tmux display-message -p -t "$1" '#{pane_active} #{window_active} #{session_attached}')
  [[ "$flags" == '1 1 '* && "$flags" != '1 1 0' ]]
}

notify_from_tmux() {
  local pane=$1 body=$2 channel tty occasion location
  channel=$(tmux show-option -g -q -v @claude_notify)
  location=$(tmux display-message -p -t "$pane" '#{session_name}:#{window_name}')
  case "${channel:-kitty}" in
    none) return 0 ;;
    system)
      if ! pane_is_visible "$pane"; then
        send_system_notification "$NOTIFY_TITLE · $location" "$body"
      fi
      ;;
    *)
      tty=$(most_recent_client_tty)
      if [[ -z "$tty" ]]; then
        return 0
      fi
      if pane_is_visible "$pane"; then
        occasion='unfocused'
      else
        occasion='always'
      fi
      write_kitty_notification "$tty" "$occasion" "$NOTIFY_TITLE · $location" "$body"
      ;;
  esac
}

notify_outside_tmux() {
  local body=$1 tty
  case "${CLAUDE_NOTIFY:-kitty}" in
    none) return 0 ;;
    system) send_system_notification "$NOTIFY_TITLE" "$body" ;;
    *)
      tty=$(claude_tty)
      if [[ -n "$tty" ]] && write_kitty_notification "$tty" 'unfocused' "$NOTIFY_TITLE" "$body" 2>/dev/null; then
        return 0
      fi
      send_system_notification "$NOTIFY_TITLE" "$body"
      ;;
  esac
}

command_set() {
  local state=$1 hook_input='' previous_state=''
  if [[ ! -t 0 ]]; then
    hook_input=$(cat)
  fi

  if [[ -z "${TMUX_PANE:-}" ]]; then
    if [[ "$state" == 'done' || "$state" == 'waiting' ]]; then
      notify_outside_tmux "$(hook_message "$state" "$hook_input")"
    fi
    return 0
  fi

  previous_state=$(pane_state "$TMUX_PANE")
  write_pane_state "$TMUX_PANE" "$state"
  refresh_window_state "$TMUX_PANE"

  if [[ "$state" == 'done' || ("$state" == 'waiting' && "$previous_state" != 'waiting') ]]; then
    notify_from_tmux "$TMUX_PANE" "$(hook_message "$state" "$hook_input")"
  fi
}

command_seen() {
  local pane=$1
  if [[ "$(pane_state "$pane")" == 'done' ]]; then
    write_pane_state "$pane" 'clear'
  fi
  refresh_window_state "$pane"
}

command_next() {
  local current_pane target
  current_pane=$(tmux display-message -p '#{pane_id}')
  target=$(tmux list-panes -a -F "#{pane_id} #{$PANE_OPTION}" | pick_next_pane "$current_pane")
  if [[ -z "$target" ]]; then
    tmux display-message 'Nenhum agent aguardando'
    return 0
  fi
  tmux switch-client -t "$target" \; select-window -t "$target" \; select-pane -t "$target"
}

main() {
  case "${1:-}" in
    set) command_set "${2:?estado}" ;;
    seen) command_seen "${2:?pane}" ;;
    next) command_next ;;
  esac
}

# Sempre exit 0 e sem saída: no PreToolUse um exit 2 bloquearia a tool, e no
# UserPromptSubmit o stdout seria injetado no contexto do Claude.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@" >/dev/null 2>&1 || true
  exit 0
fi
