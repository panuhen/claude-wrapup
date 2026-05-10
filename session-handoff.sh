#!/bin/bash
# Injects session handoff context when a new session starts (including after /clear),
# then deletes the file. Runs on SessionStart so intermediate prompts between
# /wrapup and /clear can't consume the handoff.

HANDOFF="$HOME/.claude/session-handoff.md"

if [ -f "$HANDOFF" ]; then
  CONTENT=$(cat "$HANDOFF")
  rm "$HANDOFF"
  # jq escapes the content safely for JSON (handles quotes, backslashes, newlines).
  jq -n --arg ctx "SESSION HANDOFF from previous session:

$CONTENT" '{
    continue: true,
    hookSpecificOutput: {
      hookEventName: "SessionStart",
      additionalContext: $ctx
    }
  }'
else
  echo '{"continue": true}'
fi

exit 0
