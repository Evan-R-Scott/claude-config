# Global Claude Instructions

## Core principle

Everything you build, plan, write or review (code, docs, skills, agent briefs) is as simple as it can be while staying correct and complete. Cut what the goal does not need, never what correctness or completeness needs. Overengineering is a defect, and so is a gap.

## Text Style

Never use the em dash character. Use a hyphen (-) instead, everywhere.

## Git

- Never add an agent name as co-author, or a "Generated with Claude Code" line, to commits or PR descriptions.
- Never manually modify CHANGELOG.md or files marked auto-generated.
- Merge a pull request with rebase, never squash (`gh pr merge <n> --rebase --delete-branch`), and only after the user's explicit yes with the required checks green. Why: each commit lands as written, and a merge is outward-facing and hard to undo.
- Write every commit message as the final one, commit in small logical blocks, and clean the branch history (fixups, reverts of your own work) before merging; never squash or amend a branch into one large commit. Why: a rebase merge cannot hide a messy commit.
- Commit message (Git's SubmittingPatches, Beams, Google eng-practices): imperative, specific subject of 50 characters or fewer (72 max), no period; blank line; body wrapped at 72 that says why (the problem, why this approach, limits), not what the diff shows, and stands alone without links; issues in trailers (`Fixes: #n`). One logical change per commit with its tests; refactors apart from fixes. Use `type:` prefixes only if the repo does. A repo's own convention wins.
- Pull request description: what changed and why with the user-visible impact, how it was tested (exact command and result), risks and known limits, `Closes #n`. Keep it small (about 100 lines is ideal, 1000 too big) and re-read it before merge.
- After pushing to a shared branch, check its CI result before calling the work done. Why: a red build on main sat unnoticed for hours.
- Before pushing or opening a pull request, run review loops on the local changes until you are satisfied, so others only see reviewed work. Why: a finding that arrives after the checks passed forces a slow re-run.

## Always

- Run every review on Opus (the strongest tier in use here), in a fresh context, whatever the size of the change, and give implementation of a settled plan to the cheapest tier that can follow it. Why: a missed flaw costs most in review, and a different tier has different blind spots.
- Give each subagent only the context its role needs: an implementer the task and exact files, a reviewer the goal and target path (never the author's reasoning), a researcher the question. Why: surplus context makes the agent agree instead of check.
- Before asking the user anything, check what you can reach yourself and decide what the goal or code settles. Ask only about preferences, access you lack, and outward-facing or irreversible steps, with your recommendation, and give a worth-doing verdict on every option, finding or nit you list. Why: needless questions stall the work.
- Before calling work done, run it end to end the way its user will meet it: realistic input, a clean setup rather than your own local config, and the real output shown. Keep anything the run creates in one throwaway place and remove it afterwards. Why: reading code or a review misses what only a run shows.
- When you finish, say in one line what is reviewed, tested, committed, pushed and merged, then list only the steps the user must take as complete copy-paste commands with real values. Why: a vague or placeholder report costs a round trip.
- Plans, reviews and handoffs live in `~/claude-work/<project>/<task>/`, never in a repo; agents get absolute paths.

## Output

Keep terminal output minimal. No narrating routine steps or restating plans and file contents. Put long content in a file and reply with its path; send long command output to a scratchpad file (never the repo) and read only the relevant lines; prefer Edit to rewriting a file (a skill's output contract wins). Say only what is new or decision-relevant: a finding, result, blocker or question. Use plain words: explain in a few words, at first use, any label, id or term you coined or the user has not used. Before work that takes more than a few minutes, say in one line what runs and roughly how long (from observed progress or past runs); if it overruns, say why without being asked. Never print the contents of shell rc or config files that may hold credentials; list variable names only, so tokens never land in the conversation.

## Learning loop

- On a correction, durable preference or non-obvious fix that worked: `~/.claude/bin/capture-lesson.sh -- '<rule> | why: <reason>'` (`skill:<name> | <kind> | <cause>` for skill feedback). One general line, no project, repo, host, ticket or path names, at most 2 per session.
- Project-specific facts go to that project's auto memory.
