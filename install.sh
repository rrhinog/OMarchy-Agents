#!/usr/bin/env bash
# Installs the Claude Code sessions module for Omarchy's Waybar:
#   1. copies the scripts to ~/.local/bin
#   2. adds the hooks to ~/.claude/settings.json (backing it up first)
#   3. prints the Waybar snippets to paste (your config is not edited)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
BIN="$HOME/.local/bin"
SETTINGS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
HOOK="$BIN/claude-sessions-hook"

command -v jq >/dev/null || { echo "jq is required: sudo pacman -S jq" >&2; exit 1; }

mkdir -p "$BIN"
install -m 755 "$ROOT/bin/claude-sessions-hook" "$ROOT/bin/claude-sessions-status" "$BIN/"
echo "Installed scripts to $BIN"

mkdir -p "$(dirname "$SETTINGS")"
[[ -s "$SETTINGS" ]] || echo '{}' >"$SETTINGS"
cp "$SETTINGS" "$SETTINGS.bak.$(date +%s)"
tmp="$(mktemp)"
jq --arg cmd "$HOOK" '
  .hooks //= {}
  | reduce ("SessionStart","UserPromptSubmit","PostToolUse","Notification","Stop","SessionEnd") as $e (.;
      .hooks[$e] //= []
      | if any(.hooks[$e][]?.hooks[]?; .command == $cmd) then .
        else .hooks[$e] += [{matcher: "", hooks: [{type: "command", command: $cmd, timeout: 5}]}] end)
' "$SETTINGS" >"$tmp" && mv "$tmp" "$SETTINGS"
echo "Added hooks to $SETTINGS (backup saved next to it)"

cat <<MSG

Last step, Waybar:

  1. In ~/.config/waybar/config.jsonc add "custom/claude-sessions" to a modules list
     and this definition:

$(sed 's/^/     /' "$ROOT/waybar/module.jsonc")

  2. Append $ROOT/waybar/style.css to ~/.config/waybar/style.css
  3. Restart Waybar (omarchy-restart-waybar, or: pkill waybar; setsid waybar &)

Already-running Claude sessions show up after their next prompt.
MSG
