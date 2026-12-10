#!/usr/bin/env bash

# Catppuccin Latte theme configuration

set -g @plugin 'catppuccin/tmux#v2.1.3'

# Flavour
set -g @catppuccin_flavor 'latte'
# set -g @catppuccin_flavor 'macchiato'

# Window styling
set -g @catppuccin_window_status_style 'rounded'
set -g @catppuccin_window_text "#{window_name}#{E:@claude_indicator}"
set -g @catppuccin_window_current_text "#{window_name}#{E:@claude_indicator}"

# Cores do indicador do Claude Code (claude.tmux)
set -g @claude_color_working "#{@thm_yellow}"
set -g @claude_color_waiting "#{@thm_red}"
set -g @claude_color_done "#{@thm_green}"

# Status position
set -g status-position top

# Status bar
set -g status-left-length 100
set -g status-right-length 100


set -g status-left "#{E:@catppuccin_status_session}"
set -g status-right "#{E:@catppuccin_status_application}"
set -ag status-right "#{E:@catppuccin_status_date_time}"
set -ag status-right "#{E:@catppuccin_status_user}"
