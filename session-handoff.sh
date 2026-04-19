#!/bin/bash
# Injects session handoff context on first prompt after /clear, then deletes the file.

HANDOFF="$HOME/.claude/session-handoff.md"

if [ -f "$HANDOFF" ]; then
  CONTENT=$(cat "$HANDOFF")
  rm "$HANDOFF"
  cat <<EOF
{
  "continue": true,
  "hookSpecificOutput": {
    "hookEventName": "UserPromptSubmit",
    "additionalContext": "SESSION HANDOFF from previous session:\n\n$CONTENT"
  }
}
EOF
else
  echo '{"continue": true}'
fi

exit 0
