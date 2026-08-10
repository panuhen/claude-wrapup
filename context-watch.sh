#!/bin/bash
# context-watch.sh — UserPromptSubmit hook.
# Reads real context-window usage from the session transcript and injects a
# two-stage nudge: "approaching threshold -> prepare for wrapup", then
# "at threshold -> wrap up and continue in a new session".
# Each stage fires at most once per session (state file keyed by session_id).

# ---- config (edit these) ----
WARN_PCT=45          # first nudge: start finalizing
WRAP_PCT=50          # second nudge: wrap up now
DEFAULT_WINDOW=200000
# Window size can't be read from the transcript (200k vs 1M is a beta setting it
# doesn't record), so we map the model -> window. Adjust as your models/betas change.
window_for_model() {
  case "$1" in
    claude-fable-*|claude-mythos-*)  echo 1000000 ;;  # 1M-token window
    claude-opus-*)                   echo 1000000 ;;  # all current Opus (4.6+/5) are 1M
    claude-sonnet-*)                 echo 1000000 ;;
    *)                               echo "$DEFAULT_WINDOW" ;;  # e.g. Haiku 4.5 = 200k
  esac
}
# ------------------------------

INPUT=$(cat)
TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
SESSION_ID=$(printf '%s' "$INPUT" | jq -r '.session_id // "unknown"')
[ -z "$TRANSCRIPT" ] || [ ! -f "$TRANSCRIPT" ] && exit 0

# Model from the latest assistant turn -> window size.
MODEL=$(grep '"role":"assistant"' "$TRANSCRIPT" | tail -1 | jq -r '.message.model // empty' 2>/dev/null)
WINDOW_SIZE=$(window_for_model "$MODEL")

# Last assistant message's usage = current context occupancy.
USED=$(grep '"usage"' "$TRANSCRIPT" | tail -1 | jq '
  (.message.usage.input_tokens // 0)
  + (.message.usage.cache_creation_input_tokens // 0)
  + (.message.usage.cache_read_input_tokens // 0)' 2>/dev/null)
[ -z "$USED" ] || [ "$USED" = "null" ] && exit 0

PCT=$(( USED * 100 / WINDOW_SIZE ))

STATE="/tmp/claude-ctx-${SESSION_ID}"
LAST_STAGE=$(cat "$STATE" 2>/dev/null || echo 0)

emit() {  # $1 = message
  jq -n --arg m "$1" '{hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:$m}}'
}

if [ "$PCT" -ge "$WRAP_PCT" ] && [ "$LAST_STAGE" -lt 2 ]; then
  echo 2 > "$STATE"
  emit "CONTEXT WATCH: session is at ${PCT}% of the context window (>=${WRAP_PCT}% threshold, ~${USED} tokens). Wrap up now: run /wrapup to summarize this session for handoff, then continue in a new session."
elif [ "$PCT" -ge "$WARN_PCT" ] && [ "$LAST_STAGE" -lt 1 ]; then
  echo 1 > "$STATE"
  emit "CONTEXT WATCH: session is at ${PCT}% of the context window (approaching the ${WRAP_PCT}% threshold, ~${USED} tokens). Start finalizing the current task and prepare for wrapup; a /wrapup will be suggested at ${WRAP_PCT}%."
fi

exit 0
