# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a tmux configuration repository using [TPM (Tmux Plugin Manager)](https://github.com/tmux-plugins/tpm) as a git submodule at `plugins/tpm`.

## Symlink Setup

Both `~/.tmux` and `~/.tmux.conf` are symlinked to this directory:

- `~/.tmux → ~/.config/tmux/`
- `~/.tmux.conf → ~/.config/tmux/.tmux.conf`

TPM installs plugins to `~/.tmux/plugins/` (its default), which resolves to `~/.config/tmux/plugins/`. No `TMUX_PLUGIN_MANAGER_PATH` override is needed.

## Applying Changes

- **Structural changes** (status bar layout, key bindings): `prefix + r`
- **Color changes** (theme flavour, new theme): `tmux kill-server && tmux`

## Plugin Management (TPM)

- **Install plugins**: `prefix + I`
- **Update plugins**: `prefix + U`
- **Remove unused plugins**: `prefix + alt + u`

TPM must always be initialized at the **very bottom** of `.tmux.conf`.

## Key Bindings

- **Prefix**: `Ctrl-a` (remapped from default `Ctrl-b`)
- **Reload config**: `prefix + r`
- **Pane navigation**: `prefix + h/j/k/l` (vim-style)
- **Clear screen**: `prefix + Ctrl-l` (sends `C-l` to the shell — `Ctrl-l` alone is captured by vim-tmux-navigator for pane navigation)
- **Clear scrollback**: `prefix + Ctrl-k` (clears the pane's scrollback history; does not affect a running app's context, e.g. Claude Code)
- **Split with 1/3–2/3 sizing**: `prefix + D` (splits the current pane side by side; new pane on the right gets 1/3 width, original pane keeps 2/3 — handy for running an editor and Claude Code side by side). To reset two side-by-side panes to 50/50, run `select-layout even-horizontal` from `prefix + :`.
- **Jump to next agent needing attention**: `prefix + a` (first Claude Code pane waiting for you `?`, else first finished `✓`, across all sessions — see "Claude Code status")
- **Mode keys**: vi
- **Mouse**: enabled (`set -g mouse on`) — click to focus panes, drag borders to resize, wheel scrolls scrollback, and forwards the wheel to alternate-screen apps (e.g. Claude Code in fullscreen). To select text in the terminal's own mode, hold `Option`/`Alt` while dragging.

## Structure

- `.tmux.conf` — main config; sources one theme file and loads plugins via TPM
- `themes/` — theme files, one active at a time (others commented out in `.tmux.conf`)
- `claude.tmux` — Claude Code status: indicator format and colors, notification channel, tmux focus hooks, `prefix + a`
- `scripts/claude-status.sh` — state logic called by Claude Code hooks and tmux hooks; `scripts/claude-status.test.sh` tests its pure logic
- `claude/hooks.json` — Claude Code hooks to merge into `~/.claude/settings.json` on each machine
- `plugins/` — TPM and installed plugins (not committed, managed by TPM)
- `plugins/tpm` — git submodule
- `scripts/tty-status.sh` — per-client status bar without Nerd Font glyphs for the Linux console (opt-in)
- `local.conf` — per-machine options, **gitignored**, sourced right after the theme (`source-file -q`)

## Active Plugins

- `catppuccin/tmux#v2.1.3` — active theme (declared inside `themes/catppuccin.tmux`)
- `tmux-plugins/tpm` — plugin manager (declared in `.tmux.conf`)
- `christoomey/vim-tmux-navigator` — seamless vim/tmux pane navigation (declared in `.tmux.conf`)
- `tmux-plugins/tmux-resurrect` — saves/restores sessions (windows, panes, working directories, pane contents)
- `tmux-plugins/tmux-continuum` — auto-saves every 15 min and auto-restores the last session on tmux startup

## Session Persistence (resurrect / continuum)

Protects against lost work when the tmux server dies (crash, `kill-server`, reboot).

- **Auto-save**: every 15 minutes (`@continuum-save-interval '15'`), silently in the background.
- **Auto-restore**: happens automatically the next time tmux starts (`@continuum-restore 'on'`) — no action needed.
- **Manual save**: `prefix + Ctrl-s`
- **Manual restore**: `prefix + Ctrl-r`
- Pane scrollback contents are captured (`@resurrect-capture-pane-contents 'on'`).
- Restoring brings back window/pane layout and working directories; it does **not** restore the internal state of a running program (e.g. an in-progress Claude Code conversation) — only that the pane exists again in the right directory, so you can restart the tool there. `nvim` sessions are the exception (`@resurrect-strategy-nvim 'session'` reopens the last nvim session).

## Theme Architecture

Each theme file in `themes/` is self-contained:
- Declares its own `@plugin` if needed (e.g. catppuccin, dracula, rose-pine)
- Sets `status-position`, status bar layout, and plugin-specific options
- Is sourced from `.tmux.conf` before the TPM `run` line

To show the Claude Code status indicator, a theme places `#{E:@claude_indicator}` right after the window name in its window format and may override `@claude_color_working|waiting|done` with its own palette (see "Claude Code status").

**Critical ordering rule:** `@plugin` declarations and all `@catppuccin_*` options must be set **before** TPM runs. Status bar lines using `#{E:@catppuccin_status_*}` must use `set -ag` (without the `F` flag) so they are stored as literal format strings and expanded at render time — not at config load time when catppuccin variables aren't set yet.

## Active Theme: Catppuccin Frappé (`themes/catppuccin.tmux`)

- **Flavour**: `frappe`
- **Window style**: `rounded`
- **Status left**: `session`
- **Status right**: `application` → `date_time` → `user`
- **Status lengths**: left 100, right 100

### Switching Catppuccin Flavour

Edit `themes/catppuccin.tmux` and change `@catppuccin_flavor`. Available: `mocha`, `macchiato`, `frappe`, `latte`. Requires `tmux kill-server && tmux`.

### Available Catppuccin Modules

Built-in (no extra deps): `session`, `application`, `date_time`, `directory`, `host`, `load`, `uptime`, `user`

Require extra plugins/tools: `battery`, `clima`, `cpu`, `gitmux`, `kube`, `pomodoro_plus`, `weather`

### Catppuccin Module Customization

Override module options before catppuccin loads (uses `set -ogq` — won't overwrite pre-set values):
```bash
set -g @catppuccin_<module>_icon "icon"
set -g @catppuccin_<module>_color "#{@thm_color}"
set -g @catppuccin_<module>_text "text"
```

Example already in use: `set -g @catppuccin_user_text` is not overridden (uses `#(whoami)` default).

## Per-machine options and the Linux console

This repo is shared across machines (macOS and Linux). Anything meant for only some machines must stay inert by default: guard it by OS where applicable and enable it through an option in `local.conf`, never by changing behavior for everyone. `local.conf` must stay gitignored.

- `set -g @tty_ascii on` — `.tmux.conf` then runs `scripts/tty-status.sh` (Linux only), which stores the theme's formats in `@tty-<option>-nerd` / `@tty-<option>-tty` and replaces each with `#{?#{==:#{client_termname},linux},#{E:@tty-<option>-tty},#{E:@tty-<option>-nerd}}`. Console clients get the glyph-free version; others keep the original.
- Order matters: the script reads what the theme just set, so it runs after the theme `source-file` and before TPM. It skips options that are already wrapped, so `prefix + r` is safe.
- It only covers manual themes (`tokyonight_*`); plugin-based themes keep glyphs in plugin options the script does not touch.

## Available Themes

| File | Type | Notes |
|------|------|-------|
| `catppuccin.tmux` | Plugin-based | **Active**. Declares `catppuccin/tmux#v2.1.3` |
| `tokyonight_day.tmux` | Manual (hex colors) | No extra plugin needed |
| `tokyonight_moon.tmux` | Manual (hex colors) | No extra plugin needed |
| `tokyonight_night.tmux` | Manual (hex colors) | No extra plugin needed |
| `tokyonight_storm.tmux` | Manual (hex colors) | No extra plugin needed |
| `dracula.tmux` | Plugin-based | Declares `dracula/tmux` |
| `rose-pine.tmux` | Plugin-based | Declares `rose-pine/tmux` |

To switch themes: comment the active `source-file` line in `.tmux.conf` and uncomment another, then restart tmux.

## Claude Code status

Shows, next to each window name, what the Claude Code agent in that window is doing, notifies when it needs you, and jumps to it.

| Icon | State | Set by (Claude Code hook) | Cleared when |
|------|-------|---------------------------|--------------|
| `⚙` | working | `UserPromptSubmit`, `PostToolUse` | next state |
| `?` | waiting for you | `Notification` (`permission_prompt`, `elicitation_dialog`), `PreToolUse` on `AskUserQuestion` | you answer (agent resumes) |
| `✓` | finished | `Stop` | you focus the agent's pane |

- **State storage**: pane option `@claude_pane_state`; the window option `@claude_state` holds the most urgent pane state of the window (`waiting > done > working`). They use different names because `#{@claude_state}` in a window format would otherwise resolve the active pane's option first.
- **Jump**: `prefix + a` — first `?` pane other than the current one, else first `✓`, across all sessions of the local tmux server.
- **Notification** on `✓` and on entering `?`, channel set by `@claude_notify` in `claude.tmux` (outside tmux: `CLAUDE_NOTIFY` env var):
  - `kitty` (default) — kitty desktop notification (OSC 99) written to the most recently active tmux client's tty; travels over SSH to the kitty you are looking at. Pane not visible in tmux → always shown; visible → shown only if the kitty window is unfocused. Outside tmux it is written to the `claude` process's tty (falls back to `system`).
  - `system` — `osascript` (macOS) or `notify-send` (Linux desktop, `libnotify-bin`); only when the pane is not visible in tmux.
  - `none` — off.
- **Requirements**: tmux ≥ 3.0, `focus-events on`, UTF-8 locale on the machine running tmux (otherwise glyphs render as `_`), bash. `jq` is optional (without it notifications show a generic text).
- **Limitations**:
  - `dracula` and `rose-pine` rebuild the window format inside their plugin when TPM runs and offer no option to append text after the window name, so they show no indicator.
  - The hook script relies on `$TMUX_PANE` inherited by the `claude` process. Sessions hosted by the Claude Code background daemon (e.g. resumed/forked sessions) do not inherit it and are treated as outside tmux.
- **Tests**: `bash scripts/claude-status.test.sh` (pure logic: window aggregation and next-pane choice).

## Setup on another machine

The tmux side comes with the repo; the Claude Code hooks live in the per-machine `~/.claude/settings.json` (not versioned) and must be merged once per machine.

1. Clone and link as described in `README.md` (clone to `~/.config/tmux` — the hooks and `claude.tmux` use that path — with submodules, then the `~/.tmux` / `~/.tmux.conf` symlinks).
2. Dependencies:
   ```bash
   tmux -V                      # >= 3.0
   brew install jq              # macOS (optional, recommended)
   sudo apt install jq          # Ubuntu / Raspberry Pi OS (optional, recommended)
   locale                       # must be UTF-8; on the Pi: sudo dpkg-reconfigure locales
   ```
3. Check the script is executable (git keeps the bit): `ls -l ~/.config/tmux/scripts/claude-status.sh`.
4. Merge the hooks into Claude Code settings:
   ```bash
   cp ~/.claude/settings.json ~/.claude/settings.json.bak
   jq -s '.[0] * .[1]' ~/.claude/settings.json ~/.config/tmux/claude/hooks.json > /tmp/claude-settings.json \
     && mv /tmp/claude-settings.json ~/.claude/settings.json
   ```
   No `~/.claude/settings.json` yet: `mkdir -p ~/.claude && cp ~/.config/tmux/claude/hooks.json ~/.claude/settings.json`.
   Note: `*` merges objects but replaces arrays — if that machine already has hooks for the same events (`Stop`, `PostToolUse`, …), merge those lists by hand.
5. Reload: `prefix + r` (or `tmux kill-server && tmux`) and restart running `claude` sessions.
6. Optional: `set -g @claude_notify 'system'` or `'none'` in `claude.tmux` (Linux `system` needs `sudo apt install libnotify-bin`); outside tmux, `export CLAUDE_NOTIFY=system|none`.
7. Verify: `bash ~/.config/tmux/scripts/claude-status.test.sh`, `/hooks` inside Claude Code, then send a prompt in a background window and watch `⚙` → `✓`.
