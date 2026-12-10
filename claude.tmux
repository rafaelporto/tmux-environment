# Status dos agents do Claude Code na barra do tmux.
# Estado gravado por scripts/claude-status.sh, chamado pelos hooks em claude/hooks.json.

# Canal de notificação: kitty (OSC 99, atravessa SSH) | system (osascript/notify-send) | none
set -g @claude_notify 'kitty'

# Cores padrão; o tema (carregado depois) pode sobrescrever com a própria paleta.
set -g @claude_color_working 'yellow'
set -g @claude_color_waiting 'red'
set -g @claude_color_done 'green'

# E: nas cores para expandir também valores que são referências, como #{@thm_red}.
set -g @claude_indicator "#{?#{==:#{@claude_state},working}, #[fg=#{E:@claude_color_working}]⚙,}#{?#{==:#{@claude_state},waiting}, #[fg=#{E:@claude_color_waiting}]?,}#{?#{==:#{@claude_state},done}, #[fg=#{E:@claude_color_done}]✓,}"

# Índice próprio para não sobrescrever hooks de plugins nem duplicar no reload.
set-hook -g pane-focus-in[42] "run-shell -b '~/.config/tmux/scripts/claude-status.sh seen #{pane_id}'"
set-hook -g session-window-changed[42] "run-shell -b '~/.config/tmux/scripts/claude-status.sh seen #{pane_id}'"
set-hook -g client-session-changed[42] "run-shell -b '~/.config/tmux/scripts/claude-status.sh seen #{pane_id}'"

# Salta para o próximo agent aguardando (?) e, sem nenhum, para o próximo pronto (✓).
# Uso: prefix + a
bind a run-shell -b '~/.config/tmux/scripts/claude-status.sh next'
