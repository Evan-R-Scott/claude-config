#!/bin/sh
# Black-box tests for bin/check-private-names.sh, bin/skill-check.sh, bin/lesson-check.sh,
# bin/work-check.sh, bin/project-name.sh, bin/project-init.sh and install.sh's named install and
# --list, written from their header comments, usage output, docs/README.md,
# docs/guide/how-it-works.md, skills/rules-work-files/SKILL.md and observed runs, not their source.
# Run from any directory: sh tests/bin.sh
# Needs: git, python3, GNU touch (Linux, WSL). Everything runs on a temporary copy of this checkout
# (committed clean inside the copy) with a throwaway HOME under one mktemp -d folder, removed at
# exit; the checkout and the real HOME are never used.

SRC=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P) || exit 1
WORK=$(mktemp -d) || exit 1
WORK=$(CDPATH= cd -- "$WORK" && pwd -P) || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
# A sandboxed session shows protected-name placeholders in the repo root that cannot be copied; skip them.
mkdir "$WORK/repo" && cp -a "$SRC/." "$WORK/repo" 2>/dev/null
[ -f "$WORK/repo/install.sh" ] || exit 1
R=$WORK/repo
OUT=$WORK/out
unset CLAUDE_CONFIG_DIR GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
G() { git -c user.name=test -c user.email=test@example.com -c core.hooksPath=/dev/null "$@"; }
# Start from empty inboxes and a clean tree in the copy (skill-check compares against git). A
# worktree's .git is a file pointing into the real repo; give the copy its own repo instead.
rm -rf "$R/inbox/lessons.md" "$R/inbox/lessons.processing" "$R/inbox/skills"
[ -d "$R/.git" ] || { rm -f "$R/.git" && git init -q "$R"; } || exit 1
G -C "$R" add -A >/dev/null 2>&1
G -C "$R" commit -qm 'test base' >/dev/null 2>&1
n=0 fails=0

ok() { n=$((n + 1)); echo "ok   $1"; }
fail() { n=$((n + 1)); fails=$((fails + 1)); echo "FAIL $1: $2"; }

newhome() {
  [ -n "${H:-}" ] && rm -rf "$H"
  H=$(mktemp -d "$WORK/home.XXXXXX") || exit 1
  HOME=$H XDG_CONFIG_HOME=$H/.config
  export HOME XDG_CONFIG_HOME
}
endhome() { rm -rf "$H"; H=; }

# Run a command from a folder (runin) or the throwaway HOME (run), no stdin; output to $OUT, status in $rc.
runin() { d=$1 && shift; (cd "$d" && "$@") </dev/null >"$OUT" 2>&1; rc=$?; }
run() { runin "$HOME" "$@"; }
inst() { run "$R/install.sh" "$@"; }
first() { head -3 "$OUT" | tr '\n' ' '; }

# Listing of every path under a folder (default HOME) with file checksums and link targets.
snapshot() {
  (cd "${1:-$HOME}" 2>/dev/null && find . -print | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then echo "L $p $(readlink "$p")"
    elif [ -f "$p" ]; then echo "F $p $(cksum <"$p")"
    else echo "D $p"; fi
  done)
}
# A git repo with one commit at HOME/<name>.
mkrepo() { mkdir -p "$HOME/$1" && G -C "$HOME/$1" init -q && G -C "$HOME/$1" commit -q --allow-empty -m init; }

# ------------------------------------------------------------ project-name.sh

newhome
mkrepo My_Proj
c="project-name prints the lowercased repo folder name with other characters as -"
runin "$HOME/My_Proj" "$R/bin/project-name.sh"
if [ "$rc" -eq 0 ] && [ "$(cat "$OUT")" = my-proj ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="project-name gives a worktree its main checkout's name"
G -C "$HOME/My_Proj" worktree add -q "$HOME/wt-other" >/dev/null 2>&1
runin "$HOME/wt-other" "$R/bin/project-name.sh"
if [ "$rc" -eq 0 ] && [ "$(cat "$OUT")" = my-proj ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="project-name uses the folder name outside a repo (dir argument)"
mkdir "$HOME/Plain Dir.v2"
run "$R/bin/project-name.sh" "$HOME/Plain Dir.v2"
if [ "$rc" -eq 0 ] && [ "$(cat "$OUT")" = plain-dir-v2 ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="project-name fails with no output for a missing folder"
run "$R/bin/project-name.sh" "$HOME/no-such-dir"
if [ "$rc" -ne 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
endhome

# ------------------------------------------------------------ project-init.sh

newhome
mkrepo My_Proj
S=$HOME/claude-projects
c="project-init creates the store repo and <project>/{memory,guards,bin}"
runin "$HOME/My_Proj" "$R/bin/project-init.sh"
if [ "$rc" -eq 0 ] && [ -d "$S/.git" ] && [ -d "$S/my-proj/memory" ] && [ -d "$S/my-proj/guards" ] &&
  [ -d "$S/my-proj/bin" ] && grep -q my-proj "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="project-init rerun (also from a worktree) exits 0 and changes nothing in the store"
before=$(snapshot "$S")
runin "$HOME/My_Proj" "$R/bin/project-init.sh"
rc1=$rc
G -C "$HOME/My_Proj" worktree add -q "$HOME/wt-other" >/dev/null 2>&1
runin "$HOME/wt-other" "$R/bin/project-init.sh"
if [ "$rc1" -eq 0 ] && [ "$rc" -eq 0 ] && [ "$before" = "$(snapshot "$S")" ]; then ok "$c"
else fail "$c" "exit $rc1/$rc, store: $(ls -A "$S" | tr '\n' ' ')"; fi

c="project-init links a topic skill from _topics into ~/.claude/skills"
mkdir -p "$S/_topics/topic-a" "$S/_topics/plan" "$HOME/.claude/skills/plan"
printf -- '---\nname: topic-a\ndescription: x\n---\n' >"$S/_topics/topic-a/SKILL.md"
echo mine >"$HOME/.claude/skills/plan/SKILL.md"
runin "$HOME/My_Proj" "$R/bin/project-init.sh"
if [ "$rc" -eq 0 ] && [ -L "$HOME/.claude/skills/topic-a" ] &&
  [ "$(readlink -f "$HOME/.claude/skills/topic-a")" = "$(readlink -f "$S/_topics/topic-a")" ]; then ok "$c"
else fail "$c" "exit $rc: $(first)"; fi

c="project-init keeps an existing skill that has a topic's name"
if [ ! -L "$HOME/.claude/skills/plan" ] && [ "$(cat "$HOME/.claude/skills/plan/SKILL.md")" = mine ]; then ok "$c"
else fail "$c" "skills/plan replaced: $(ls -la "$HOME/.claude/skills" | tr '\n' ' ')"; fi
endhome

newhome
mkrepo proj
c="project-init fails when ~/claude-projects is a file, leaving it alone"
echo keep >"$HOME/claude-projects"
runin "$HOME/proj" "$R/bin/project-init.sh"
if [ "$rc" -ne 0 ] && [ -f "$HOME/claude-projects" ] && [ "$(cat "$HOME/claude-projects")" = keep ]; then ok "$c"
else fail "$c" "exit $rc: $(first)"; fi
endhome

# ------------------------------------------------------------ check-private-names.sh

newhome
S=$HOME/claude-projects
# Projects: one real name, one under 4 characters, this repo copy's own name, and one exempted with "!".
mkdir -p "$S/zephyrion" "$S/abc" "$S/$(basename "$R")" "$S/tables"
printf 'hostalpha.example\nTKTX\n!tables\n' >"$S/private-words.txt"
CPN=$R/bin/check-private-names.sh
# msg TEXT: run the hook in commit-msg mode on a message file holding TEXT.
msg() { printf '%s\n' "$1" >"$WORK/msg"; run "$CPN" "$WORK/msg"; }
# blocked_all/passed_all TEXT...: $bad lists the texts that did not get the expected result.
blocked_all() { bad=; for t in "$@"; do msg "$t"; [ "$rc" -ne 0 ] || bad="$bad [$t]"; done; }
passed_all() { bad=; for t in "$@"; do msg "$t"; [ "$rc" -eq 0 ] || bad="$bad [$t: $(first)]"; done; }

c="check-private-names passes a clean commit message"
passed_all "Fix the parser for empty input" "Add tests for the installer"
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "blocked:$bad"; fi

c="check-private-names blocks a project name in any case and names it"
msg "Fix build for Zephyrion"
if [ "$rc" -ne 0 ] && grep -qi zephyrion "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="check-private-names blocks words from private-words.txt (host, ticket prefix)"
blocked_all "moved to hostalpha.example today" "TKTX-123 fix"
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "passed:$bad"; fi

c="check-private-names matches whole words only, other characters counting as -"
blocked_all "the Zephyrion_thing" "pre-zephyrion-post" "hostalpha-example"
b1=$bad
passed_all "zephyrionx and xzephyrion"
if [ -z "$b1$bad" ]; then ok "$c"; else fail "$c" "wrong:$b1$bad"; fi

c="check-private-names skips names under 4 characters, the repo's own name and !-exempted words"
passed_all "abc is short" "$(basename "$R") itself" "tables are fine"
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "blocked:$bad"; fi

c="check-private-names is silent and passes when there is no store"
mv "$S" "$HOME/moved-store"
msg "Fix build for Zephyrion"
if [ "$rc" -eq 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
mv "$HOME/moved-store" "$S"

# Pre-commit mode: staged changes in a scratch repo.
mkrepo scratch
P=$HOME/scratch
printf 'zephyrion line\nkeep\n' >"$P/old.txt"
G -C "$P" add old.txt && G -C "$P" commit -qm base
pre() { runin "$P" "$CPN"; }

c="check-private-names pre-commit passes clean staged lines"
echo "hello world" >"$P/new.txt" && G -C "$P" add new.txt
pre
if [ "$rc" -eq 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="check-private-names pre-commit blocks a staged added line with a project name"
echo "see Zephyrion" >>"$P/new.txt" && G -C "$P" add new.txt
pre
if [ "$rc" -ne 0 ] && grep -qi zephyrion "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
G -C "$P" reset -q && rm -f "$P/new.txt"

c="check-private-names pre-commit blocks a project name in a new file path"
mkdir "$P/zephyrion" && echo hi >"$P/zephyrion/a.md" && G -C "$P" add zephyrion/a.md
pre
if [ "$rc" -ne 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
G -C "$P" reset -q && rm -rf "$P/zephyrion"

c="check-private-names pre-commit ignores a removed line holding a name"
printf 'keep\n' >"$P/old.txt" && G -C "$P" add old.txt
pre
if [ "$rc" -eq 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
endhome

# ------------------------------------------------------------ skill-check.sh

newhome
SC=$R/bin/skill-check.sh
restore() { G -C "$R" checkout -q -- skills; }
bump() { sed -i 's/version: "1.0.0"/version: "1.0.1"/' "$R/skills/plan/SKILL.md"; }
edit() { sed -i '$s/$/ (edited)/' "$R/skills/plan/SKILL.md"; }
has() { grep -q "^$1 $2:" "$OUT"; }

c="skill-check with no or unknown arguments prints usage and exits nonzero"
bad=
for a in "" bogus eligible; do
  run "$SC" $a
  [ "$rc" -ne 0 ] && grep -q usage "$OUT" || bad="$bad [$a: exit $rc]"
done
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "$bad"; fi

c="skill-check eligible accepts a repo skill"
run "$SC" eligible plan
if [ "$rc" -eq 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="skill-check eligible refuses a missing skill, a path-like name and a symlinked (vendored) skill, with a reason"
bad=
for s in no-such-skill ../plan owasp-security; do
  run "$SC" eligible "$s"
  [ "$rc" -eq 1 ] && [ -s "$OUT" ] || bad="$bad [$s: exit $rc]"
done
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "accepted:$bad"; fi

SN=$WORK/snap
run "$SC" snapshot "$SN"
c="skill-check check passes an in-place edit with a version bump"
bump && edit
run "$SC" check plan "$SN"
if [ "$rc" -eq 0 ] && ! grep -q '^FAIL' "$OUT" && has PASS version; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check fails an edit without a version bump"
edit
run "$SC" check plan "$SN"
if [ "$rc" -eq 1 ] && has FAIL version; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check fails a change outside the skill's folder"
echo extra >>"$R/skills/review/SKILL.md"
run "$SC" check plan "$SN"
if [ "$rc" -eq 1 ] && has FAIL scope; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check fails an added em dash and a name that differs from the folder"
bump && printf 'x \342\200\224 y\n' >>"$R/skills/plan/SKILL.md" && sed -i 's/^name: plan$/name: planx/' "$R/skills/plan/SKILL.md"
run "$SC" check plan "$SN"
if [ "$rc" -eq 1 ] && has FAIL style && has FAIL frontmatter; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check only flags (exit 0) growth and a ticket-like id"
bump && echo "See ABCD-1234 for the case." >>"$R/skills/plan/SKILL.md"
run "$SC" check plan "$SN"
if [ "$rc" -eq 0 ] && has FLAG size && has FLAG project-signal; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check ignores a path already dirty at snapshot time"
echo extra >>"$R/skills/review/SKILL.md"
run "$SC" snapshot "$WORK/snap2"
bump && edit
run "$SC" check plan "$WORK/snap2"
if [ "$rc" -eq 0 ] && has PASS scope; then ok "$c"; else fail "$c" "exit $rc: $(grep -v '^PASS' "$OUT" | tr '\n' ' ')"; fi
restore

c="skill-check check fails on a missing snapshot file"
run "$SC" check plan "$WORK/no-such-snap"
if [ "$rc" -ne 0 ] && grep -q '^FAIL' "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
endhome

# ------------------------------------------------------------ lesson-check.sh

newhome
LC=$R/bin/lesson-check.sh
lesson() { run "$R/bin/capture-lesson.sh" -- "$1"; }
outcome() { run "$R/bin/capture-skill-outcome.sh" -- "$1"; }
msgof() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["systemMessage"])' "$OUT" 2>&1; }

c="lesson-check is silent with empty inboxes"
run "$LC"
if [ "$rc" -eq 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="lesson-check is silent at 2 pending lessons"
lesson 'Rule one | why: one' && lesson 'Rule two | why: two'
run "$LC"
if [ "$rc" -eq 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="lesson-check reports 3 pending lessons as a JSON systemMessage"
lesson 'Rule three | why: three'
run "$LC"
m=$(msgof)
if [ "$rc" -eq 0 ] && [ "$m" = "3 lessons pending, run /curate" ]; then ok "$c"; else fail "$c" "exit $rc: $m"; fi

c="lesson-check counts inbox/lessons.processing together with lessons.md"
mv "$R/inbox/lessons.md" "$R/inbox/lessons.processing"
lesson 'Rule four | why: four'
run "$LC"
m=$(msgof)
if [ "$rc" -eq 0 ] && [ "$m" = "4 lessons pending, run /curate" ]; then ok "$c"; else fail "$c" "exit $rc: $m"; fi
rm -f "$R/inbox/lessons.md" "$R/inbox/lessons.processing"

c="lesson-check reports 3 skill outcomes across skills, separately from lessons"
outcome 'plan | gap | cause one' && outcome 'plan | missed | cause two' && outcome 'review | other | cause three'
lesson 'Only one | why: one'
run "$LC"
m=$(msgof)
if [ "$rc" -eq 0 ] && [ "$m" = "3 skill outcomes pending, run /improve-skill" ]; then ok "$c"; else fail "$c" "exit $rc: $m"; fi
rm -rf "$R/inbox/skills" "$R/inbox/lessons.md"

c="lesson-check says project notes need tidying for an initialized project with an index over 40 lines"
mkrepo Proj
runin "$HOME/Proj" "$R/bin/project-init.sh"
i=0; while [ "$i" -lt 41 ]; do echo "- note $i"; i=$((i + 1)); done >"$HOME/claude-projects/proj/memory/MEMORY.md"
runin "$HOME/Proj" "$LC"
m=$(msgof)
case $m in *'over 40'*'/curate-project'*) ok "$c" ;; *) fail "$c" "exit $rc: $m" ;; esac

c="lesson-check says nothing about project notes outside an initialized project"
mkrepo Other
runin "$HOME/Other" "$LC"
if [ "$rc" -eq 0 ] && ! grep -q curate-project "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi
endhome

# ------------------------------------------------------------ work-check.sh

newhome
WC=$R/bin/work-check.sh
mkrepo My_Proj
CW=$HOME/claude-work
task() { mkdir -p "$CW/$1/$2" && printf '%s\ngoal: test\n' "$3" >"$CW/$1/$2/state.md"; }

c="work-check is silent with no ~/claude-work"
runin "$HOME/My_Proj" "$WC"
if [ "$rc" -eq 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="work-check ignores a state.md whose status line has a trailing space"
task my-proj loose 'status: active '
runin "$HOME/My_Proj" "$WC"
if [ "$rc" -eq 0 ] && [ ! -s "$OUT" ]; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="work-check lists this project's active task and where work files live"
task my-proj fix-bug 'status: active'
runin "$HOME/My_Proj" "$WC"
if [ "$rc" -eq 0 ] && grep -qxF "Work files: $CW" "$OUT" && grep -q 'Active tasks for this project' "$OUT" &&
  grep -qF "$CW/my-proj/fix-bug/state.md" "$OUT" && ! grep -q loose "$OUT" && ! grep -q eligible "$OUT"; then ok "$c"
else fail "$c" "exit $rc: $(tr '\n' ' ' <"$OUT")"; fi

c="work-check lists the same active task from a worktree"
G -C "$HOME/My_Proj" worktree add -q "$HOME/wt-other" >/dev/null 2>&1
runin "$HOME/wt-other" "$WC"
if [ "$rc" -eq 0 ] && grep -qF "$CW/my-proj/fix-bug/state.md" "$OUT"; then ok "$c"; else fail "$c" "exit $rc: $(first)"; fi

c="work-check counts done and idle tasks of any project for cleanup, without listing other projects' tasks"
task other old 'status: done'
task other stale 'status: active'
touch -d '20 days ago' "$CW/other/stale/state.md" "$CW/other/stale"
runin "$HOME" "$WC"
if [ "$rc" -eq 0 ] && grep -q '^2 task(s) eligible for cleanup' "$OUT" && ! grep -q 'Active tasks' "$OUT"; then ok "$c"
else fail "$c" "exit $rc: $(tr '\n' ' ' <"$OUT")"; fi
endhome

# ------------------------------------------------------------ install.sh --list and named install

newhome
c="install --list names every skill, shows requirements, exits 0 and changes nothing"
inst --list
bad=
for d in "$R"/skills/*/; do
  s=$(basename "$d")
  [ -f "$d/SKILL.md" ] || continue
  grep -q "^$s\( \|\$\)" "$OUT" || bad="$bad $s"
done
if [ "$rc" -ne 0 ] || [ -n "$(ls -A "$HOME")" ]; then fail "$c" "exit $rc, HOME: $(ls -A "$HOME" | tr '\n' ' ')"
elif [ -n "$bad" ]; then fail "$c" "not listed:$bad"
elif ! grep -q '^plan .*requires: pr-info' "$OUT" || ! grep -q '^curate .*full install only' "$OUT"; then fail "$c" "no requires/full-install markers"
else ok "$c"; fi
endhome

newhome
c="install <name> links that skill and what it requires, and nothing else"
inst plan
links=$(cd "$HOME" && find . ! -type d | LC_ALL=C sort | tr '\n' ' ')
if [ "$rc" -eq 0 ] && [ "$links" = "./.claude/skills/plan ./.claude/skills/pr-info " ] &&
  [ "$(readlink -f "$HOME/.claude/skills/plan")" = "$(readlink -f "$R/skills/plan")" ] &&
  [ "$(readlink -f "$HOME/.claude/skills/pr-info")" = "$(readlink -f "$R/skills/pr-info")" ]; then ok "$c"
else fail "$c" "exit $rc, created: $links"; fi

c="install <name> rerun is idempotent"
before=$(snapshot)
inst plan
if [ "$rc" -eq 0 ] && [ "$before" = "$(snapshot)" ]; then ok "$c"; else fail "$c" "exit $rc, tree under HOME changed"; fi
endhome

c="install refuses an unknown skill or a full-install-only skill, creating nothing"
bad=
for a in no-such-skill "plan no-such-skill" curate; do
  newhome
  inst $a
  [ "$rc" -ne 0 ] && [ -z "$(ls -A "$HOME")" ] || bad="$bad [$a: exit $rc]"
  endhome
done
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "accepted:$bad"; fi

newhome
c="install --dry-run <name> changes nothing"
inst --dry-run plan
if [ "$rc" -eq 0 ] && [ -z "$(ls -A "$HOME")" ]; then ok "$c"; else fail "$c" "exit $rc, HOME: $(ls -A "$HOME" | tr '\n' ' ')"; fi

c="install <name> backs up an existing real skill folder before linking"
mkdir -p "$HOME/.claude/skills/plan" && echo MINE-MARKER >"$HOME/.claude/skills/plan/SKILL.md"
inst plan
if [ "$rc" -eq 0 ] && [ -L "$HOME/.claude/skills/plan" ] && grep -rqs MINE-MARKER "$HOME/.claude/backups"; then ok "$c"
else fail "$c" "exit $rc: $(first)"; fi
endhome

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
