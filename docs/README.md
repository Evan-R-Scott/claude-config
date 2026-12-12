# Maintenance and setup

Read this to maintain the learning loop, set up a new laptop, or undo a curation. Read [guide/how-it-works.md](guide/how-it-works.md) to understand how capture and curation work.

- `CLAUDE.md` holds the always-on rules. The topic rules (`workflow`, `testing`, `communication`) are skills (`skills/rules-*`) that load when their description matches the step: in a measured run this loaded the rules in 78% of tasks, against 17% for read-this-doc lines in CLAUDE.md.
- The rule skills hold general lessons, each capped at 80 lines. `rules-work-files` is different: it is hand-maintained (the layout and rules for agent working files in `~/claude-work`) and is not a curate target.
- While you work, Claude records general lessons with `bin/capture-lesson.sh` into `inbox/lessons.md` (local to each machine, not in git). A start-of-session reminder appears when 3 or more are pending.
- Likewise, Claude records skill outcomes (a skill missed something, flagged wrongly, gave a wrong step or lacked an instruction) with `bin/capture-skill-outcome.sh` into `inbox/skills/<skill>.md` (local, not in git). Run `/improve-skill` to turn them into general edits of the skills: it shows each skill's diff and checks, and writes and commits one skill at a time only after you confirm. It takes no arguments; skip a skill at its prompt.
- Run `/curate` to merge them into the rule skills. It shows a diff and writes lessons only after you confirm (before that it only pulls and commits a checkpoint of your own uncommitted edits to the docs). The promotion gate is defined in `skills/curate/SKILL.md`.
- A session start also says when this project's notes need tidying (over 40 index lines, never curated, or 30 days since the last curate). Project-specific lessons never enter this repo: they go to the project's auto memory and a private store (`~/claude-projects`); run `/curate-project` in a project to tidy them and turn checkable mistakes into project guards.

## Maintenance routine

| When | Do | Where |
|---|---|---|
| Session start shows "N lessons pending" | Run `/curate` in Claude Code | any folder |
| `/curate` shows its diff | Check each promoted rule is general (no project, host or path names) and rejected ones deserve rejecting, then confirm | the diff in the session |
| `/curate` asks "push now?" | Answer yes so other laptops get it | pushes to GitHub |
| Session start shows "N skill outcomes pending" | Run `/improve-skill` in Claude Code, check each diff is a general rule and not task-specific, confirm or skip | any folder |
| An improve commit looks wrong | `git -C ~/claude-config revert <commit>` (one commit per skill; needs a clean index) | `~/claude-config` |
| Now and then (monthly) | Skim the rule skills, delete or fix rules that no longer hold | `~/claude-config/skills/rules-*/SKILL.md`, `~/claude-config/CLAUDE.md` |
| Another laptop | `git -C ~/claude-config pull --recurse-submodules && ~/claude-config/install.sh` (the installer links new skills, and merges new settings; without it a pull alone changes nothing in `~/.claude`) | that laptop |
| Session start says "N tasks eligible for cleanup" | Run `~/.claude/bin/work-clean.sh`, read the list, then `~/.claude/bin/work-clean.sh --apply` | any folder |
| Curate result looks wrong | Finished run: `git -C ~/claude-config revert <commit>`. Unfinished run: `git -C ~/claude-config checkout -- CLAUDE.md skills/rules-* bin/guards` and delete files it created with `git -C ~/claude-config clean -f -- skills/rules-* bin/guards` | `~/claude-config` |

Pending lessons: `cat ~/claude-config/inbox/lessons.md` (local to each laptop, not in git). Lessons are captured automatically when you correct Claude or state a preference. Curation is deliberately manual so nothing is written to your global rules without your review.

## Session cost

`./install.sh` sets up a status line, one setting and a cost check that keep session cost visible and low (needs `python3`):

- **Status line** (`bin/statusline.py`, runs by itself): shows `$<estimated cost> | <N>% context` for the current session. Nothing to run. When the percentage is high or the cost climbs, finish the task and `/clear` before an unrelated one: every request re-reads the whole context.
- **Setting** (in `settings.shared.json`, applied by the installer): Bash output past 10,000 characters is cut to a short preview plus a file path (`bashOutputMaxChars`). Edit the value in `~/.claude/settings.json` to change it on one machine.
- **Cost check** (`/cost-check [days]`, default 7): run it to see whether cost moved and what drives it. It runs the cost report for the last N days against the N before, checks a few indicators (context length, tool-result size, subagent share, model mix), names the costliest sessions and suggests a fix only for an indicator that is too high. Use it after you change a rule or setting, when usage or a bill looks high, and about monthly.
- **Cost report** (`bin/cost-report.py`, the script behind it, also runnable by hand): prices every request in dollars by its own model and cache lifetime from your local transcripts (`~/.claude/projects`), main sessions and subagents separately. Edit the `PRICES` table at the top of the script when prices change or a new model appears; requests on an unlisted model are left out of the dollar figures, and the report says so.

```
~/.claude/bin/cost-report.py --days 7                            # last 7 days vs the 7 before
~/.claude/bin/cost-report.py --until 2026-12-09                  # everything up to a date
~/.claude/bin/cost-report.py --since 2026-12-10 --out after.txt  # from a date on, also saved
```

Dates are UTC and inclusive. The figures are list-price estimates, not a bill, and a busy week moves them on its own, so read the indicators and the costliest sessions first and the week-over-week change second. To test one change, compare cost per request (not totals) across two similar periods.

## New laptop

1. Install `git` and `python3`, then clone this repo anywhere and run `./install.sh`.
2. Log in to Claude Code. Credentials, history and plugins stay local to each machine and are never in this repo.
3. Employer-specific skills are kept out of this repo on purpose.
4. If you keep a project store, clone it to `~/claude-projects`, then run `/curate-project` once in each project you work on: it brings that project's notes back and links topic skills.

## Vendored skills

`owasp-security` comes from [agamm/claude-code-owasp](https://github.com/agamm/claude-code-owasp) as a git submodule (`vendor/`), pinned to a reviewed commit. Nothing changes in anyone's Claude sessions until they update.

- A plain `git clone` is enough: `./install.sh` fetches the submodules itself.
- Anyone can pull the latest with `./install.sh --update`. It moves only the vendored skills to their upstream tip and prints what changed. Skim it: it is third-party text that Claude will follow.
- If you maintain this repo, commit the new pointer afterwards (`git add vendor && git commit`), so everyone else gets it with `git pull --recurse-submodules` (a plain `git pull` leaves the submodule at its old commit, and `./install.sh` does not move it).

## Notes

- Linux and WSL are tested. macOS is untested. Native Windows is unsupported (use WSL).
- `./install-dotfiles.sh` is a separate installer for the shell and terminal config. See [../dotfiles/README.md](../dotfiles/README.md).
- Claude Code ignores a symlinked `~/.claude/CLAUDE.md` in Cowork desktop sessions; the CLI is unaffected.
- `./install.sh` backs up anything it replaces under `~/.claude/backups/` and prints the path.

## Tests

`tests/guards.sh` checks the guards against sample tool calls, and `tests/install.sh` checks the installer and `work-clean.sh` in a throwaway home, and `tests/scripts.sh` checks the capture scripts, `--no-sandbox` and `install-dotfiles.sh`, `tests/bin.sh` checks the session hooks, the private-name gate and the project scripts, and `tests/upgrade.sh` checks the sandbox write protection and skill linking (`sh tests/<name>.sh`); CI runs all five on every push. The tests stay in the repo clone: the installer never copies or links them into `~/.claude`. New guard cases are written by an agent that has not seen the guard code (see `/curate`).

Tip: `~/.claude` links into this clone, so whichever branch is checked out is your live global config. Keep the clone on `main` and develop in a worktree (`git worktree add ../claude-config-dev -b <task>`), then merge.

## Sandbox

`settings.shared.json` turns on Claude Code's Bash sandbox (needs `bubblewrap` and `socat` on Linux/WSL2; without them commands run unsandboxed). In it:

- Commands can write only to the project, `~/claude-work` and this repo's `inbox/`. They cannot read `~/.zshrc.secrets` or the other hidden credential folders.
- Network access is limited to the PyPI and npm registries, which trigger no prompt; any other host prompts (set `sandbox.network.strictAllowlist` to block instead). A command can send anything it can read to an allowed host, so keep the list short and add your own hosts (for example your Confluence site) to `sandbox.network.allowedDomains` in `~/.claude/settings.json`.
- The installer makes this repo's `bin/`, `skills/`, `dotfiles/`, `vendor/`, `.git`, `CLAUDE.md`, `settings.shared.json` and the two installers read-only inside the sandbox (`sandbox.filesystem.denyWrite`), because hooks and the installer run them outside it. Edit them with Claude's Edit tool, which is not sandboxed. `~/claude-projects` is not writable from the sandbox for the same reason.
- `git`, `gh`, `acli` and the two lesson-capture scripts run outside the sandbox when they are the whole command (run them on their own or with `git -C`: `cd x && git push` can stay sandboxed and then fails). They need credentials the sandbox hides, and its placeholder files make `git add -A` unreliable.
- Deny rules for `Read(...)` stop the Read tool everywhere, but the sandbox honors them for shell commands only for plain folder paths: on Linux a wildcard such as `//**/.env` is not enforced there, so a script can still read a `.env` file. A tool that must read a denied credential fails until you add its path to `sandbox.filesystem.allowRead` (or exclude the command with `sandbox.excludedCommands`).
- The installer never overwrites an existing `sandbox` block. To install without the sandbox run `./install.sh --no-sandbox`; to turn it off later set `sandbox.enabled` to `false` in `~/.claude/settings.json` or use `/sandbox`.
- Settings the repo later removes are not removed from machines that already installed them; delete those by hand.
