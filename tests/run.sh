#!/usr/bin/env bash
# Simulates Claude Code hook events and checks the Waybar output.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export CLAUDE_SESSIONS_DIR="$(mktemp -d)"
trap 'rm -rf "$CLAUDE_SESSIONS_DIR"; kill $SLEEPER 2>/dev/null || true' EXIT
HOOK="$ROOT/bin/claude-sessions-hook" STATUS="$ROOT/bin/claude-sessions-status"
fail=0
check() { # name, jq-expression that must be true
  if "$STATUS" | jq -e "$2" >/dev/null; then echo "ok   $1"; else echo "FAIL $1"; "$STATUS"; fail=1; fi
}
# A live process stands in for each Claude process (the hook records its PPID).
sleep 300 & SLEEPER=$!
ev() { # session event [extra json]
  jq -nc --arg s "$1" --arg e "$2" --argjson x "${3:-{\}}" \
     '{session_id:$s, hook_event_name:$e, cwd:"/home/me/code/proj-\($s)"} + $x' \
  | bash -c "exec \"$HOOK\""
}

check "no sessions -> hidden"            '.class=="empty" and .text==""'
ev a SessionStart
check "one idle session"                 '.class=="idle" and (.tooltip|test("1 session\n"))'
ev a UserPromptSubmit
ev b SessionStart
check "working beats idle"               '.class=="working" and (.tooltip|test("2 sessions"))'
ev b Notification '{"message":"Claude needs your permission to use Bash","notification_type":"permission_prompt"}'
check "waiting beats working"            '.class=="waiting" and (.tooltip|test("Needs you")) and (.tooltip|test("permission to use Bash"))'
check "waiting session listed first"     '.tooltip|split("\n")[1]|test("proj-b")'
ev b PostToolUse
check "approval -> working again"        '.class=="working"'
ev a Stop; ev b Stop
check "stop -> idle"                     '.class=="idle"'
ev a Notification '{"message":"Claude is waiting for your input","notification_type":"idle_prompt"}'
check "idle reminder is not 'needs you'" '.class=="idle"'
ev b SessionEnd
check "session end removes it"           '(.tooltip|test("1 session\n")) and (.tooltip|test("proj-b")|not)'
# Dead process cleanup: fake a session whose pid no longer exists.
jq -n '{id:"z",cwd:"/x/dead",status:"working",since:1,pid:999999}' >"$CLAUDE_SESSIONS_DIR/z.json"
check "dead sessions are pruned"         '(.tooltip|test("dead")|not)'
for s in c d e f g h i; do ev $s UserPromptSubmit; done
check "many sessions -> counts"          '.text|test("●</span>7 .*○</span>1$")'
ev c Notification '{"message":"<b>&</b>"}'
check "markup in messages is escaped"    '.tooltip|test("&lt;b&gt;&amp;")'
exit $fail
