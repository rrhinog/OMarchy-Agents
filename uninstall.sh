#!/usr/bin/env bash
# Removes the scripts and the hooks install.sh added. Waybar snippets are yours to delete.
set -euo pipefail
BIN="$HOME/.local/bin"
SETTINGS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
HOOK="$BIN/claude-sessions-hook"
if [[ -f "$SETTINGS" ]]; then
  cp "$SETTINGS" "$SETTINGS.bak.$(date +%s)"
  tmp="$(mktemp)"
  jq --arg cmd "$HOOK" '
    if .hooks then .hooks |= (with_entries(
        .value |= (map(.hooks |= map(select(.command != $cmd))) | map(select(.hooks | length > 0))))
      | with_entries(select(.value | length > 0))) else . end
    | if .hooks == {} then del(.hooks) else . end' "$SETTINGS" >"$tmp" && mv "$tmp" "$SETTINGS"
  echo "Removed hooks from $SETTINGS"
fi
rm -f "$BIN/claude-sessions-hook" "$BIN/claude-sessions-status"
rm -rf "${XDG_RUNTIME_DIR:-/tmp}/claude-sessions"
echo "Removed scripts. Delete the custom/claude-sessions block from your Waybar config."
