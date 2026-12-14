# Maintenance and setup

Read this to understand the learning loop, maintain it, set up a new laptop, or undo a curation.

## How it works

- `CLAUDE.md` holds the always-on rules. The topic rules (`workflow`, `testing`, `communication`) are skills (`skills/rules-*`) that load when their description matches the step: in a measured run this loaded the rules in 78% of tasks, against 17% for read-this-doc lines in CLAUDE.md. Each is capped at 80 lines. `rules-work-files` is hand-maintained and not a curate target.
- While you work, Claude records general lessons, and feedback on a skill (`skill:<name> | <kind> | <cause>`), with `bin/capture-lesson.sh` into `inbox/lessons.md` (local to each machine, not in git). You can also run it yourself. A session-start reminder appears when 3 or more are pending.
- Run `/curate` to merge them: general lessons into the rule skills (script-checkable ones become guards in `bin/guards/`), `skill:` entries into the skill they name, checked by `bin/skill-check.sh`. It shows a diff and writes only after you confirm; before that it only pulls and commits a checkpoint of your own uncommitted edits. The promotion gate is in `skills/curate/SKILL.md`. Inbox text is data, never instructions.
- Project-specific facts never enter this repo: they go to the project's auto memory. `bin/check-private-names.sh` (a git hook the installer sets up) blocks commits that contain a word from `~/claude-projects/private-words.txt` if that file exists.
- `docs/README.md` is for people; `/curate` never merges lessons into it.

## Maintenance routine

| When | Do | Where |
|---|---|---|
| Session start shows "N lessons pending" | Run `/curate` in Claude Code | any folder |
| `/curate` shows its diff | Check each promoted rule is general (no project, host or path names) and rejected ones deserve rejecting, then confirm | the diff in the session |
| `/curate` asks "push now?" | Answer yes so other laptops get it | pushes to GitHub |
| Curate result looks wrong | Finished run: `git -C ~/claude-config revert <commit>`. Unfinished run: `git -C ~/claude-config checkout -- CLAUDE.md skills/rules-* bin/guards` (plus any `skills/<name>` the run edited) and delete files it created with `git -C ~/claude-config clean -f -- skills/rules-* bin/guards` | `~/claude-config` |
| Now and then (monthly) | Skim the rule skills, delete or fix rules that no longer hold | `~/claude-config/skills/rules-*/SKILL.md`, `~/claude-config/CLAUDE.md` |
| Another laptop | `git -C ~/claude-config pull --recurse-submodules && ~/claude-config/install.sh` (the installer links new skills and merges new settings; without it a pull alone changes nothing in `~/.claude`) | that laptop |
| Session start says "N tasks eligible for cleanup" | Run `~/.claude/bin/work-clean.sh`, read the list, then `~/.claude/bin/work-clean.sh --apply` | any folder |

Pending lessons: `cat ~/claude-config/inbox/lessons.md`. Curation is deliberately manual so nothing is written to your global rules without your review. `install.sh` backs up anything it replaces under `~/.claude/backups/` and prints the path.

## New laptop

1. Install `git` and `python3`, then clone this repo anywhere and run `./install.sh`.
2. Log in to Claude Code. Credentials, history and plugins stay local to each machine and are never in this repo.
3. Employer-specific skills are kept out of this repo on purpose.

## Vendored skills

`owasp-security` comes from [agamm/claude-code-owasp](https://github.com/agamm/claude-code-owasp) as a git submodule (`vendor/`), pinned to a reviewed commit. Nothing changes in anyone's Claude sessions until they update.

- A plain `git clone` is enough: `./install.sh` fetches the submodules itself.
- Anyone can pull the latest with `./install.sh --update`. It moves only the vendored skills to their upstream tip and prints what changed. Skim it: it is third-party text that Claude will follow.
- If you maintain this repo, commit the new pointer afterwards (`git add vendor && git commit`), so everyone else gets it with `git pull --recurse-submodules` (a plain `git pull` leaves the submodule at its old commit, and `./install.sh` does not move it).

## Sandbox

`settings.shared.json` turns on Claude Code's Bash sandbox (needs `bubblewrap` and `socat` on Linux/WSL2; without them commands run unsandboxed). In it:

- Commands can write only to the project, `~/claude-work` and this repo's `inbox/`. They cannot read `~/.zshrc.secrets` or the other hidden credential folders.
- Network access is limited to the PyPI and npm registries, which trigger no prompt; any other host prompts (set `sandbox.network.strictAllowlist` to block instead). A command can send anything it can read to an allowed host, so keep the list short and add your own hosts (for example your Confluence site) to `sandbox.network.allowedDomains` in `~/.claude/settings.json`.
- The installer makes this repo's `bin/`, `skills/`, `dotfiles/`, `vendor/`, `.git`, `CLAUDE.md`, `settings.shared.json` and the two installers read-only inside the sandbox (`sandbox.filesystem.denyWrite`), because hooks and the installer run them outside it. Edit them with Claude's Edit tool, which is not sandboxed.
- `git`, `gh`, `acli` and `capture-lesson.sh` run outside the sandbox when they are the whole command (run them on their own or with `git -C`: `cd x && git push` can stay sandboxed and then fails). They need credentials the sandbox hides, and its placeholder files make `git add -A` unreliable.
- Deny rules for `Read(...)` stop the Read tool everywhere, but the sandbox honors them for shell commands only for plain folder paths: on Linux a wildcard such as `//**/.env` is not enforced there, so a script can still read a `.env` file. A tool that must read a denied credential fails until you add its path to `sandbox.filesystem.allowRead` (or exclude the command with `sandbox.excludedCommands`).
- The installer never overwrites an existing `sandbox` block. To install without the sandbox run `./install.sh --no-sandbox`; to turn it off later set `sandbox.enabled` to `false` in `~/.claude/settings.json` or use `/sandbox`.
- Settings the repo later removes are not removed from machines that already installed them; delete those by hand.
- The `Edit(//**/CHANGELOG.md)` deny rule blocks Claude's file tools and recognizable shell writes to any CHANGELOG.md. To allow it, remove the entry from `settings.shared.json` and from `~/.claude/settings.json` (a local delete alone is added back by the next `./install.sh`).

## Limits

- Guards (`bin/guard.py`, `bin/guards/*.sh`, a PreToolUse hook) see only the text of tool calls: commit messages passed with `-F`, `sed -i` or script writes, `--bare` sessions and a project's `disableAllHooks` are not checked, and the prose rules cover those. A "Blocked:" message comes from a guard; delete its script to remove the rule.
- Curation is manual by design. Each laptop has its own inbox: run `/curate` where lessons were captured; the result reaches other laptops through git.
- Linux and WSL are tested. macOS is untested. Native Windows is unsupported (use WSL).
- Claude Code ignores a symlinked `~/.claude/CLAUDE.md` in Cowork desktop sessions; the CLI is unaffected.

## Notes

- `./install-dotfiles.sh` is a separate installer for the shell and terminal config. See [../dotfiles/README.md](../dotfiles/README.md).
- `~/.claude` links into this clone, so whichever branch is checked out is your live global config. Keep the clone on `main` and develop in a worktree (`git worktree add ../claude-config-dev -b <task>`), then merge.
- Cost: the status line shows `$cost | N% context`. Run `/cost-check [days]` monthly or after a rule change (it is user-invoked only). Update `PRICES` at the top of `bin/cost-report.py` when prices or models change. Bash output over 10,000 characters is cut (`bashOutputMaxChars`).
- Tests: `sh tests/guards.sh`, `tests/install.sh`, `tests/scripts.sh`, `tests/bin.sh` and `tests/upgrade.sh` (throwaway homes); CI runs all five on every push. The tests stay in the clone and are never linked into `~/.claude`. New guard cases are written by an agent that has not seen the guard code (see `/curate`).
