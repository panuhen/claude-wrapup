Summarize the current session for handoff to a new session. Write the summary to a file at `$HOME/.claude/session-handoff.md`.

$ARGUMENTS

The summary should include:

1. **What we worked on** — features, bugs, refactors, discussions (be specific with file paths and branch names)
2. **Key decisions made** — architectural choices, tradeoffs, things we agreed on
3. **Current state** — what's done, what's in progress, what's blocked
4. **Open threads** — anything unfinished or that needs follow-up
5. **Important context** — anything non-obvious that the next session needs to know

Keep it concise but complete — aim for under 3000 characters. Use markdown formatting.

Also update memory files if anything from this session is worth keeping long-term (user preferences, project decisions, etc.) — but the handoff file is for ephemeral session context that doesn't belong in permanent memory.

After writing the file, tell the user the handoff is saved and they can `/clear` when ready.
