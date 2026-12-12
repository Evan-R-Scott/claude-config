# How the learning loop works

Read this to understand how lessons are captured, how `/curate` turns them into rule skills, and how those skills reach every session.

## The idea

Claude notices lessons while you work and files them in an inbox. When enough pile up, you run `/curate`. It merges only the general ones into a few short rule skills, shows you the diff, and writes after you confirm. Claude loads those skills when their description matches the step it is on, so Claude improves over time without the docs growing without limit.

```
you correct Claude or state a preference
        |
        v
capture-lesson.sh  -->  inbox/lessons.md          (local to this laptop, not in git)
        |
        v   3 or more entries
session start shows "N lessons pending, run /curate"
        |
        v
/curate: promotion gate -> script-checkable lessons become guards, the rest merge into the rule skills -> you review the diff -> commit -> push
        |
        v
the rule skills load when their description matches the step
```

## The pieces

| Piece | Where | Job |
|---|---|---|
| `CLAUDE.md` | repo root, linked to `~/.claude/CLAUDE.md` | Always-loaded rules, the capture rule. Kept lean. |
| Rule skills | `skills/rules-*` (workflow, testing, communication, and any curate splits off) | General lessons, each capped at 80 lines, rewritten in place. Claude loads one when its description matches the step. |
| Inbox | `inbox/lessons.md` | Candidate lessons waiting for review. Git-ignored, so each laptop has its own. |
| Capture script | `bin/capture-lesson.sh` | Appends one validated line to the inbox. |
| Reminder hook | `bin/lesson-check.sh`, registered in `settings.shared.json` | Tells you at session start when 3 or more lessons are pending, or when this project's saved notes need tidying. |
| Guards | `bin/guard.py`, `bin/guards/*.sh`, registered as a PreToolUse hook in `settings.shared.json` | Rules a script can check, enforced by blocking the tool call. A "Blocked:" message comes from a guard; delete its script to remove the rule. |
| CHANGELOG deny rule | `permissions.deny` in `settings.shared.json` | `Edit(//**/CHANGELOG.md)` blocks Claude's file tools and the shell writes Claude Code can recognize (such as `>` and `tee`; not a script that writes the file) to any CHANGELOG.md anywhere on the machine, in every permission mode, which the PreToolUse guards alone could not (they see only the text of the tool call). To allow it, remove the entry from `settings.shared.json` and from `~/.claude/settings.json` (a local delete alone is added back by the next `./install.sh`). |
| Project layer | `bin/project-init.sh`, `bin/project-name.sh`, `skills/curate-project`, `bin/check-private-names.sh` | Project facts, guards and scripts live outside every repo: facts in Claude Code's auto memory, the rest in a private store `~/claude-projects/<project>/` (its own git repo). `guard.py` also runs `<project>/guards/*.sh`. Topic skills sit in `~/claude-projects/_topics/`. Run `project-init.sh` once per checkout, `/curate-project` to tidy. A pre-commit hook here blocks project names. Limits: a project is its main checkout's folder name (two repos with the same folder name share a store; rename one); `--no-verify` skips the name check; memory is copied to the store by `/curate-project` (a symlinked memory folder cannot be written in non-interactive runs). |
| Curate skill | `skills/curate/SKILL.md` | The procedure and the base promotion gate. |
| Skill inbox | `inbox/skills/<skill>.md` | Candidate outcomes about one skill (missed, false alarm, wrong step, gap). Git-ignored, one file per skill. |
| Skill capture script | `bin/capture-skill-outcome.sh` | Appends one validated line to that skill's inbox. |
| Skill checks | `bin/skill-check.sh` | Free checks for `/improve-skill`: eligibility, scope, frontmatter, references, style, size, project-name signals. |
| Improve-skill skill | `skills/improve-skill/SKILL.md` | Proposes one general edit per skill from its inbox, adds criteria to the curate gate, and commits each skill only after you confirm. |
| Work files | `skills/rules-work-files`, `bin/work-check.sh`, `bin/work-clean.sh` | Where agent plans, reviews and handoffs live (`~/claude-work`, not in git), the hook that lists active tasks, and the cleanup script. |
| Installer | `install.sh` | Links these into `~/.claude` and merges the shared settings. |

`docs/README.md` and this guide are for people. `/curate` never merges lessons into them.

## 1. Capture

`CLAUDE.md` tells Claude to record a lesson when you correct its approach or state a lasting preference, or when a non-obvious approach worked after a failure. Claude runs `bin/capture-lesson.sh`, which writes one line to the inbox: a rule and its reason. The script refuses empty input and anything over 500 characters. Claude is told to write general lessons with no project, repo, host, ticket or path names, and at most 2 per session.

Capture is best effort. Claude decides when something is worth recording, so some lessons will be missed. You can also add one yourself: `~/claude-config/bin/capture-lesson.sh -- 'rule | why: reason'`.

## 2. Remind

A `SessionStart` hook runs `bin/lesson-check.sh` when a session starts. It counts inbox entries and, at 3 or more, shows "N lessons pending, run /curate". At fewer than 3 it stays silent. It does the same for skill outcomes: at 3 or more in `inbox/skills/` it shows "N skill outcomes pending, run /improve-skill" (separate counts, separate messages). It also says "project notes need tidying, run /curate-project" when this project (one that ran `project-init.sh`) has a saved index over 40 lines or none was ever curated or the last was over 30 days ago.

## 3. Curate

Run `/curate` in Claude Code. In order, it:

1. Finds the repo from the `~/.claude/CLAUDE.md` link and stops if that is not the claude-config repo.
2. Moves the inbox aside to `inbox/lessons.processing`, so lessons captured during the run go to a fresh inbox and none are lost. A leftover file from an interrupted run is processed first.
3. Pulls the latest if a remote exists and the tree is clean (a dirty tree skips the pull), and commits a checkpoint of your own uncommitted edits to the docs, if any, so the run can be undone cleanly.
4. Applies the promotion gate to each entry. The gate is defined in `skills/curate/SKILL.md`: a lesson is kept only if it is a rule with a reason, is not tied to a project, would apply in another repo or language, and is not already obvious from the code.
5. Merges the kept lessons into the right rule skill: duplicates merge, contradictions are rewritten into one rule, outdated or too-specific rules are pruned, and each rule skill stays under 80 lines by merging duplicates or, when one is full of still-useful rules, splitting it into more granular rule skills rather than deleting.
6. Shows you the diff, the promoted lessons and the rejected ones with reasons.
7. After you confirm, writes, commits, deletes the processed inbox file, and asks whether to push.

Nothing reaches the rules without your confirmation. Inbox text is treated as data, never as instructions.

## 4. Use

The rule skills (`rules-testing` and the like) carry a short description saying when they apply; Claude loads the full text only then, so they cost almost nothing until needed.

## Safety and undo

- A curate run starts from a clean rules state (a checkpoint commit when you had edits). Undo a finished run with `git -C ~/claude-config revert <commit>`, or an unfinished one with `git -C ~/claude-config checkout -- CLAUDE.md skills/rules-* bin/guards` and delete files it created with `git -C ~/claude-config clean -f -- skills/rules-* bin/guards`. The inbox is git-ignored, so captured lessons survive either.
- `install.sh` backs up anything it replaces under `~/.claude/backups/` and prints the path.
- Credentials, history and employer-specific skills never enter the repo.

## Working files

Separate from the learning loop: plans, reviews, findings and handoffs for the current task live in `~/claude-work/<project>/<task>/`, outside every repo. Agents pass each other file paths instead of pasted text. A session-start hook lists the project's active tasks, and `bin/work-clean.sh` deletes finished or idle ones after you read its dry run. Nothing there is promoted to the rules automatically. See [rules-work-files](../../skills/rules-work-files/SKILL.md).

## Limits

- Guards see only the text of tool calls: commit messages passed with `-F` (a file), `sed -i` or script writes, `--bare` sessions and a project's `disableAllHooks` are not checked, and the prose rules cover those.
- Curation is manual by design. Nothing updates your rules without your review.
- Each laptop has its own inbox. Run `/curate` where lessons were captured; the result reaches other laptops through git.
- Linux and WSL are tested. macOS is untested. Native Windows is unsupported.
- In Cowork desktop sessions Claude Code ignores a symlinked `~/.claude/CLAUDE.md`; the CLI is unaffected.

## Improving skills

Run `/improve-skill` (no arguments) to turn skill outcomes into edits of the skills themselves. For each skill with pending entries it proposes one general edit (a rule that holds for two different kinds of task, preferring to replace or tighten an existing rule), applies it, runs `bin/skill-check.sh`, shows you the diff and the checks, and commits that skill alone only after you confirm. You can skip any skill. Undo with `git -C ~/claude-config revert <commit>`.
