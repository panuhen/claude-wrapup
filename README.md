# claude-wrapup

A `/wrapup` slash command and `UserPromptSubmit` hook for Claude Code that hands off session context to a fresh session.

Run `/wrapup`, then `/clear`, then your next prompt — the handoff from the previous session is injected automatically and the file self-cleans.

## Why

`/compact` keeps the summary inside the context window (still costs tokens) and carries context rot forward. `/clear` loses everything. `/wrapup` writes a short, steerable brief to disk so the next session starts fresh but not empty.

## How it works

1. `/wrapup` — Claude writes a session summary to `~/.claude/session-handoff.md`.
2. `/clear` (or start a new session) — the `SessionStart` hook reads the handoff, injects it as `additionalContext` for the new session, then deletes the file.

The hook runs on `SessionStart` (not `UserPromptSubmit`), so prompts you send between `/wrapup` and `/clear` can't accidentally consume the handoff.

Steer the summary with arguments:

```
/wrapup focus on the migration blockers
```

## Install

Copy the two files into your Claude config:

```
cp wrapup.md ~/.claude/commands/wrapup.md
cp session-handoff.sh ~/.claude/hooks/session-handoff.sh
chmod +x ~/.claude/hooks/session-handoff.sh
```

Register the hook in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash ~/.claude/hooks/session-handoff.sh"
          }
        ]
      }
    ]
  }
}
```

If you already have other `SessionStart` hooks, add this one to the existing array rather than replacing it.

The script uses `jq` to safely escape the handoff content into JSON, so make sure `jq` is installed (it ships by default on most systems).

## Files

- `wrapup.md` — the slash command prompt (uses `$ARGUMENTS` for steering)
- `session-handoff.sh` — the hook script that injects and deletes the handoff file

## Usage

```
# end of session
/wrapup
/clear

# new session
> pick up where we left off
```

The handoff is injected once and deleted, so it only fires on the first prompt after `/clear`.
