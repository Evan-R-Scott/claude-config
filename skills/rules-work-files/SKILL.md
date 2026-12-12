---
name: rules-work-files
description: "Where agent working files live and what they contain: layout, state.md, handoff and cleanup rules. Use before handing work to a subagent or another session, or before writing a plan, review, finding or handoff that more than one session will read."
---

# Work files

Hand-maintained, not a /curate target. Applies when handing work to a subagent or another session, or when writing a plan, review, finding or handoff that more than one session will read.

Working files are data for the current task, not configuration. They live in `~/claude-work`, outside every repository and outside `~/.claude`, so they are never committed or synced. Lessons that apply everywhere go through the learning loop instead.

## Layout

```
~/claude-work/
  <project>/          the main checkout's name, lowercase, characters outside a-z 0-9 - become "-"
    _shared/          project-wide material that outlives tasks (scope anchors, standing briefs); never cleaned
    <task>/           a short slug of a-z 0-9 - only; create the project folder with `mkdir -p`, then the task folder with plain `mkdir` (no -p), which fails if it exists so two sessions cannot share a slug
      state.md        written by the session that owns the task
      <kind>-<n>.md   one file per output: plan, review, findings, handoff, brief, notes, or another kind
```

- The project is the repository's main checkout, so its worktrees share one project. Outside a repository it is the folder name.
- `state.md` has the exact, newline-terminated line `status: active`, `status: done` or `status: abandoned` in its first 10 lines (no trailing space), then the goal, decisions with their reasons, what is done and what is open, the exact next steps, blockers and the list of files: enough for a fresh session to continue from it alone. Without a valid status line the folder is not treated as a task.
- Every other file has a `based_on:` line naming the commit or files it was derived from.

## Rules

1. Hand over absolute file paths, never the task folder. A subagent returns the path it wrote plus at most 3 lines, not the content.
2. Need-to-know: give an agent only the files meant for it, per the subagent-context rule in CLAUDE.md. A re-review gets the new work and the same anchor, not earlier rounds. This is a convention, not a guarantee.
3. Use a file only for long content or when more than one session reads it; short content goes inline.
4. Write to `state.md` at milestones (a decision is made, a step finishes, before a handoff, before long or risky work), as short appended entries, not every turn. Whatever stays only in the conversation is lost at /compact or a new session.
5. A file whose `based_on` no longer matches the current commit or sources is suspect: verify it before trusting it.

## Cleanup

A SessionStart hook (`bin/work-check.sh`) lists the current project's newest active tasks (`work-clean.sh --active`) and says how many tasks across all projects are due for cleanup (`--count`). `bin/work-clean.sh` lists them (a dry run, which also lists any folder holding a `state.md` that it skipped, with the reason, such as a bad name or status line); `--apply` deletes. Idleness is judged by file modification times, so a restore that preserves old times makes a fresh task look idle. A task is due when its status is done or abandoned, or when no file in it changed for 14 days, whatever its status. Review reports (`~/claude-work/reviews/`) and `_shared` are not cleaned: delete old ones by hand. It never touches `_shared`, symlinks, names outside the allowed characters or folders without a valid `state.md`.
Known limits: the scripts take a few seconds per thousand tasks (the hook is cut off after 5 s), so clean up regularly; a checkout made with a separate git dir is named after that git dir, not the checkout.
