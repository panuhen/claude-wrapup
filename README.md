# claude-wrapup

A `/wrapup` slash command plus two Claude Code hooks that together manage session context: one **watches** how full the context window is and nudges you to wrap up, the other **hands off** your summary into a fresh session.

The loop: work → `context-watch` nudges you near your threshold → `/wrapup` writes a brief → `/clear` → the handoff is injected into the new session automatically and the file self-cleans.

## Why

`/compact` keeps the summary inside the context window (still costs tokens) and carries context rot forward. `/clear` loses everything. `/wrapup` writes a short, steerable brief to disk so the next session starts fresh but not empty — and `context-watch` tells you *when* it's time to do that instead of you having to guess.

## The three pieces

| File | Type | Role |
|------|------|------|
| `context-watch.sh` | `UserPromptSubmit` hook | Reads live context usage and nudges you at two thresholds |
| `wrapup.md` | slash command | Writes a session summary to `~/.claude/session-handoff.md` |
| `session-handoff.sh` | `SessionStart` hook | Injects that summary into the next session, then deletes it |

### 1. `context-watch.sh` — the nudge

On every prompt you submit, this hook reads the **real** context-window occupancy from the session transcript (the last assistant turn's `usage`: `input + cache_creation + cache_read` tokens) and divides by the window size for the current model. It then injects a two-stage nudge:

- **≥ `WARN_PCT` (default 45%)** — "approaching the threshold, start finalizing and prepare for wrapup."
- **≥ `WRAP_PCT` (default 50%)** — "wrap up now: run `/wrapup`, then continue in a new session."

Each stage fires **at most once per session** (state is tracked in `/tmp/claude-ctx-<session_id>`), so it nudges rather than nags.

**It's a nudge, not an auto-trigger.** Hooks can't run a slash command themselves — they can only inject text. So `context-watch` surfaces the suggestion; you (or Claude, acting on the injected note) then run `/wrapup`.

**Why the model→window map?** The transcript records the model but *not* the window size (200k vs the 1M-token beta isn't stored anywhere), so the script maps model → window in `window_for_model()`. Adjust it as your models or betas change:

```bash
window_for_model() {
  case "$1" in
    claude-fable-*|claude-mythos-*)  echo 1000000 ;;  # 1M-token window
    claude-opus-*)                   echo 1000000 ;;  # all current Opus (4.6+/5) are 1M
    claude-sonnet-*)                 echo 1000000 ;;
    *)                               echo "$DEFAULT_WINDOW" ;;  # e.g. Haiku 4.5 = 200k
  esac
}
```

### 2. `/wrapup` — the summary

`/wrapup` writes a concise session brief (what we did, key decisions, current state, open threads, non-obvious context) to `~/.claude/session-handoff.md`. Steer it with arguments:

```
/wrapup focus on the migration blockers
```

### 3. `session-handoff.sh` — the handoff

Runs on `SessionStart` (including after `/clear`). If a handoff file exists, it injects it as `additionalContext` for the new session, then deletes it. Running on `SessionStart` (not `UserPromptSubmit`) means prompts you send between `/wrapup` and `/clear` can't accidentally consume the handoff.

## Adjusting

Everything tunable lives at the top of `context-watch.sh`:

- `WARN_PCT` / `WRAP_PCT` — the two nudge thresholds, as a percentage of the window. On a 1M window, 45%/50% ≈ 450k/500k tokens. Raise them (e.g. 70/80) for more runway before wrapping up.
- `DEFAULT_WINDOW` — fallback window size (tokens) for any model not in the map.
- `window_for_model()` — the model → window-size lookup (see above).

Steer the summary itself by editing `wrapup.md`, or per-invocation with `/wrapup <instructions>`.

## Install

Copy the files into your Claude config:

```bash
cp wrapup.md          ~/.claude/commands/wrapup.md
cp session-handoff.sh ~/.claude/hooks/session-handoff.sh
cp context-watch.sh   ~/.claude/hooks/context-watch.sh
chmod +x ~/.claude/hooks/session-handoff.sh ~/.claude/hooks/context-watch.sh
```

Register both hooks in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "UserPromptSubmit": [
      {
        "matcher": "",
        "hooks": [
          { "type": "command", "command": "bash $HOME/.claude/hooks/context-watch.sh", "timeout": 5 }
        ]
      }
    ],
    "SessionStart": [
      {
        "matcher": "",
        "hooks": [
          { "type": "command", "command": "bash $HOME/.claude/hooks/session-handoff.sh" }
        ]
      }
    ]
  }
}
```

If you already have `UserPromptSubmit` or `SessionStart` hooks, add these to the existing arrays rather than replacing them. Hooks load at startup, so changes take effect on your next session.

Both scripts use `jq` to build/escape JSON safely — make sure `jq` is installed (it ships by default on most systems).

## Usage

```
# during a session, context-watch nudges you as you approach the threshold...

# when nudged (or whenever you like)
/wrapup
/clear

# new session
> pick up where we left off
```

The handoff is injected once and deleted, so it only fires on the first prompt after `/clear`.
