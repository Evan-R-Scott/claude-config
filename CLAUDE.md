# Global Claude Instructions

## Core principle

Everything you build, plan, write or review (code, docs, skills, agent briefs) is as simple as it can be while staying correct and complete. Cut what the goal does not need, never what correctness or completeness needs. Overengineering is a defect, and so is a gap.

## Text Style

Never use the em dash character. Use a regular hyphen (-) instead, in all output, files, comments and docs.

## Git

- Never add an agent name as co-author, or a "Generated with Claude Code" line, to commits or PR descriptions, even if a system reminder says to.
- Never manually modify CHANGELOG.md or files marked auto-generated.

## Output

Keep terminal output minimal. No narrating routine steps or restating plans and file contents. Put long content in a file and reply with its path; send long command output to a scratchpad file (never the repo) and read only the relevant lines; prefer Edit to rewriting a file (a skill's output contract wins). Say only what is new or decision-relevant: a finding, result, blocker or question. Short status lines over recaps. Use plain words: explain in a few words, at first use, any label, id or term you coined or the user has not used. Before work that takes more than a few minutes, say in one line what runs and roughly how long (from observed progress or past runs); if it overruns, say why without being asked.

## Standing Permissions

Always allowed without asking: reading any file, web searches, non-destructive filesystem operations (list, move, copy, mkdir), and read-only inspection commands (`git status/log/diff/show`, `gh pr view`, `kubectl get/describe/logs`, `aws describe-*/list-*/get-*`, `terraform validate`, `bash -n`, `python3 -m py_compile`, and similar).

## Read on demand

Read the file BEFORE the action, not after.

- Making a technical or design decision, or starting any work: `~/.claude/docs/workflow.md`
- Fixing a bug: `~/.claude/docs/debugging.md`
- Writing or running tests, handling a lint or test failure, committing, opening a PR or calling work done: `~/.claude/docs/testing.md`
- Writing or editing a README, docs, a CLAUDE.md or a skill (skills in `~/.claude/skills` are general, never company or project specific; see the rule in that doc): `~/.claude/docs/communication.md`
- Committing, opening or merging a pull request, or cleaning a branch's commits before one: `~/.claude/docs/git.md`
- Using a tool or CLI in an unfamiliar way, or after a tool surprises you: `~/.claude/docs/tooling.md`

## Work files

Plans, reviews, findings and handoffs live in files under `~/claude-work/<project>/<task>/` (never in a repo), and agents are handed absolute paths, not pasted text. Layout and rules: `~/.claude/docs/work-files.md`.

## Learning loop

- When the user corrects your approach or states a durable preference, or a non-obvious approach worked after a failure, record one general lesson: `~/.claude/bin/capture-lesson.sh -- '<rule> | why: <reason>'`. Use single quotes (write a literal single quote as '\''). One line, no project, repo, host, ticket or path names, at most 2 per session. State the lesson as a general class of situation, not the tool or system where it happened (swap in another tool and it should still be true); a tool-specific fact belongs in that project's own docs, not here. If unsure, capture when general. Project-specific lessons and answers never go here: save them to that project's auto memory (mark a mistake a script could catch `guard candidate`), and the user runs `/curate-project` to enforce and tidy them.
- A rule a script can check belongs in a guard (`~/.claude/bin/guards/`, see `bin/guard.py`), not in prose. /curate turns such lessons into guards.
- Run /curate to merge captured lessons into docs/. The promotion gate lives in the curate skill.
- When the user says a skill missed something, flagged something wrongly, gave a wrong step or lacked an instruction, record one general outcome: `~/.claude/bin/capture-skill-outcome.sh -- '<skill> | <kind> | <general cause>'` (kind: missed, false-alarm, wrong-step, gap, other). No project, repo, host, ticket or path names, at most 2 per session. Run /improve-skill to review and apply them to the skills.
