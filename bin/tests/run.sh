#!/bin/sh
# Plain-sh tests for the skill feedback loop. Run: sh bin/tests/run.sh
# Every test runs in a temp copy; nothing touches the real ~/.claude or this clone.
SRC=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd -P)
EMDASH=$(printf '\342\200\224')
PASS=0
FAILN=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILN=$((FAILN + 1)); printf 'FAIL: %s\n' "$1"; }
t() { # t <name> <command...> : passes when the command succeeds
  n=$1; shift
  if "$@" >/dev/null 2>&1; then ok; else bad "$n"; fi
}
tn() { # tn <name> <command...> : passes when the command fails
  n=$1; shift
  if "$@" >/dev/null 2>&1; then bad "$n"; else ok; fi
}

# A temp clone: scripts copied in, git repo with one committed fixture skill and one other skill.
mk() {
  T=$(mktemp -d) || exit 1
  mkdir -p "$T/bin" "$T/skills" "$T/docs"
  cp "$SRC"/bin/*.sh "$T/bin/"
  cp -R "$SRC/bin/tests/fixtures/fixture-skill" "$T/skills/fixture-skill"
  mkdir -p "$T/skills/other-skill"
  printf -- '---\nname: other-skill\ndescription: "Another invented skill."\n---\nBody.\n' > "$T/skills/other-skill/SKILL.md"
  printf 'skill-inbox/\n' > "$T/.gitignore"
  git -C "$T" init -q && git -C "$T" -c user.name=t -c user.email=t@t add -A &&
    git -C "$T" -c user.name=t -c user.email=t@t commit -qm init
}
cap() { sh "$T/bin/capture-skill-outcome.sh" -- "$1"; }
chk() { sh "$T/bin/skill-check.sh" "$@"; }

# ---- capture script
mk
t "capture accepts a valid entry" cap 'fixture-skill | missed | a rule was skipped when input was empty'
[ "$(grep -c '^- ' "$T/skill-inbox/fixture-skill.md")" = 1 ] && ok || bad "capture appends exactly one line"
[ ! -e "$T/skill-inbox/other-skill.md" ] && ok || bad "capture writes only that skill's file"
cap 'fixture-skill | gap | cause with | a pipe inside' >/dev/null 2>&1
grep -q 'cause with | a pipe inside' "$T/skill-inbox/fixture-skill.md" && ok || bad "capture keeps a pipe inside the cause"
tn "capture rejects unknown skill" cap 'nope | missed | x'
tn "capture rejects dot" cap '. | missed | x'
tn "capture rejects dotdot" cap '.. | missed | x'
tn "capture rejects ../bin" cap '../bin | missed | x'
tn "capture rejects slash" cap 'a/b | missed | x'
tn "capture rejects uppercase" cap 'Fixture-Skill | missed | x'
tn "capture rejects unknown kind" cap 'fixture-skill | bogus | x'
tn "capture rejects empty cause" cap 'fixture-skill | missed | '
tn "capture rejects empty line" cap ''
tn "capture rejects 501 chars" cap "fixture-skill | missed | $(printf 'x%.0s' $(seq 1 480))"
tn "capture rejects missing fields" cap 'fixture-skill'
# a newline in the argument becomes a space: still one line
cap 'fixture-skill | other | line one
line two' >/dev/null 2>&1
[ "$(grep -c '^- ' "$T/skill-inbox/fixture-skill.md")" = 3 ] && ok || bad "capture folds a newline into one line"
# a skill folder created after the scripts were written is accepted (no per-skill code)
mkdir "$T/skills/late-skill"; printf -- '---\nname: late-skill\ndescription: "x"\n---\n' > "$T/skills/late-skill/SKILL.md"
t "capture accepts a skill added later" cap 'late-skill | gap | no instruction covered the case'
# symlinked skill refused
ln -s "$T/skills/other-skill" "$T/skills/linked"
tn "capture rejects a symlinked skill" cap 'linked | missed | x'
# no SKILL.md refused
mkdir "$T/skills/empty"
tn "capture rejects a folder without SKILL.md" cap 'empty | missed | x'
# opt-out
printf -- '---\nname: other-skill\ndescription: "x"\nmetadata:\n  version: "1"\n  improvable: false\n---\n' > "$T/skills/other-skill/SKILL.md"
tn "capture rejects improvable:false under metadata" cap 'other-skill | missed | x'
printf -- '---\nname: other-skill\ndescription: "x"\nimprovable: false\n---\n' > "$T/skills/other-skill/SKILL.md"
t "top-level improvable is ignored" cap 'other-skill | missed | x'
printf -- '---\nname: other-skill\ndescription: "x"\nmetadata:\n  improvable: true\n---\n' > "$T/skills/other-skill/SKILL.md"
t "improvable:true is eligible" cap 'other-skill | missed | x'
rm -rf "$T" "$T.snap"

# ---- installed path: ~/.claude/bin is a symlink into the clone
mk; H=$(mktemp -d); mkdir -p "$H/.claude/skills"; ln -s "$T/bin" "$H/.claude/bin"
ln -s "$T/skills/fixture-skill" "$H/.claude/skills/fixture-skill"
t "eligibility works through a symlinked bin" sh "$H/.claude/bin/skill-check.sh" eligible fixture-skill
t "capture works through a symlinked bin" sh "$H/.claude/bin/capture-skill-outcome.sh" -- 'fixture-skill | gap | x'
[ -f "$T/skill-inbox/fixture-skill.md" ] && ok || bad "capture through a symlinked bin writes into the clone"
rm -rf "$T" "$H"

# ---- inbox directory absent is created
mk; rm -rf "$T/skill-inbox"
t "capture creates the inbox directory" cap 'fixture-skill | gap | x'
[ -d "$T/skill-inbox" ] && ok || bad "inbox dir exists after capture"
rm -rf "$T" "$T.snap"

# ---- hook
mk
hook() { sh "$T/bin/lesson-check.sh"; }
[ -z "$(hook)" ] && ok || bad "hook silent with nothing pending (no skill-inbox dir)"
mkdir -p "$T/skill-inbox"
cap 'fixture-skill | gap | one' >/dev/null; cap 'fixture-skill | gap | two' >/dev/null
[ -z "$(hook)" ] && ok || bad "hook silent below 3"
cap 'other-skill | gap | three' >/dev/null
[ "$(hook)" = '{"systemMessage":"3 skill outcomes pending, run /improve-skill"}' ] && ok || bad "hook skill message only: $(hook)"
printf -- '- a\n- b\n- c\n' > "$T/docs/_inbox.md"
[ "$(hook)" = '{"systemMessage":"3 lessons pending, run /curate. 3 skill outcomes pending, run /improve-skill"}' ] && ok || bad "hook both messages: $(hook)"
rm -f "$T/skill-inbox/"*.md
[ "$(hook)" = '{"systemMessage":"3 lessons pending, run /curate"}' ] && ok || bad "hook lesson message only: $(hook)"
printf -- '- x\n- y\n- z\n' > "$T/skill-inbox/fixture-skill.rejected"
[ "$(hook)" = '{"systemMessage":"3 lessons pending, run /curate"}' ] && ok || bad "hook ignores the rejected file"
rm -rf "$T" "$T.snap"

# ---- skill-check
# the snapshot file lives outside the temp clone, as in real use (a scratch file)
snap() { chk snapshot "$T.snap"; }
res() { chk check fixture-skill "$T.snap"; }
mk; snap
out=$(res); echo "$out" | grep -q '^PASS scope' && ok || bad "scope passes on an untouched tree"
# edit inside the skill: bump version, scope ok
sed -i 's/1.0.0/1.0.1/; s/Say hello./Say hello plainly./' "$T/skills/fixture-skill/SKILL.md"
out=$(res); echo "$out" | grep -q '^PASS scope' && echo "$out" | grep -q '^PASS version' && ok || bad "valid edit passes scope and version"
chk check fixture-skill "$T.snap" >/dev/null && ok || bad "valid edit exits 0"
# version not bumped
mk; snap; sed -i 's/Say hello./Say hello plainly./' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FAIL version' && ok || bad "unbumped version fails"
rm -rf "$T" "$T.snap"
# touching another skill fails
mk; snap; echo more >> "$T/skills/other-skill/SKILL.md"
res | grep -q '^FAIL scope' && ok || bad "edit of another skill fails scope"
rm -rf "$T" "$T.snap"
# already-dirty unrelated file: untouched is not flagged, a further edit is
mk; echo dirty >> "$T/skills/other-skill/SKILL.md"; snap
sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^PASS scope' && ok || bad "pre-existing dirty unrelated file is not flagged"
echo again >> "$T/skills/other-skill/SKILL.md"
res | grep -q '^FAIL scope' && ok || bad "re-edit of an already-dirty unrelated file is caught"
rm -rf "$T" "$T.snap"
# new file in an already-untracked directory is caught
mk; mkdir "$T/scratch"; echo a > "$T/scratch/a"; snap; echo b > "$T/scratch/b"
sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FAIL scope' && ok || bad "new file in an already-untracked dir is caught"
rm -rf "$T" "$T.snap"
# broken frontmatter, em dash, references, growth, lint
mk; snap; sed -i 's/^name: fixture-skill/name: wrong/; s/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FAIL frontmatter' && ok || bad "wrong name fails frontmatter"
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"; printf 'a %s b\n' "$EMDASH" >> "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FAIL style' && ok || bad "em dash fails"
res | grep -q '^FLAG size' && ok || bad "growth is flagged with numbers"
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/; s#references/notes.md#references/gone.md#' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FLAG references' && ok || bad "missing reference is flagged"
res | grep -q '^FAIL' && bad "missing reference must not block" || ok
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
printf 'See https://example.com/x and /home/someone/f, ABC-123, a@b.io, host.internal, ~/.claude/docs, <site>.example.net, UTF-8.\n' >> "$T/skills/fixture-skill/SKILL.md"
l=$(res | grep '^FLAG project-signal')
for w in url path ticket-like-id email host-like-name; do echo "$l" | grep -q "$w" && ok || bad "lint reports $w"; done
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
printf 'Use ~/.claude/docs and <site>.example.net and UTF-8 and SHA-256 for a plain rule.\n' >> "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^PASS project-signal' && ok || bad "lint does not flag placeholders, the ~/.claude tree or standards tokens"
rm -rf "$T" "$T.snap"
# a new untracked file inside the skill is seen and allowed
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"; printf 'x\n' > "$T/skills/fixture-skill/references/new.md"
res | grep -q '^PASS scope' && ok || bad "new file inside the skill passes scope"
rm -rf "$T" "$T.snap"

# ---- paths with spaces and non-ASCII
mk; mkdir "$T/docs dir"; echo a > "$T/docs dir/f one.txt"; echo a > "$T/é.txt"; snap
echo b >> "$T/docs dir/f one.txt"; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^FAIL scope' && ok || bad "edit of an untracked file with a space is caught"
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"; echo n > "$T/skills/fixture-skill/references/my notes.md"
res | grep -q '^PASS scope' && ok || bad "a new file with a space inside the skill passes scope"
res | grep -q '^FLAG size' && ok || bad "size check handles a file with a space"
rm -rf "$T" "$T.snap"
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"; echo n > "$T/é.txt"
res | grep -q '^FAIL scope' && ok || bad "a new non-ASCII file outside the skill is caught"
rm -rf "$T" "$T.snap"
# CRLF frontmatter
mk; snap; sed -i 's/$/\r/; s/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"
res | grep -q '^PASS frontmatter' && ok || bad "CRLF frontmatter is read"
rm -rf "$T" "$T.snap"
# lint: absolute paths and addresses
mk; snap; sed -i 's/1.0.0/1.0.1/' "$T/skills/fixture-skill/SKILL.md"; printf 'Read /etc/passwd or C:\\Users\\x at 10.0.0.5 but say and/or freely.\n' >> "$T/skills/fixture-skill/SKILL.md"
l=$(res | grep '^FLAG project-signal'); for w in path ip-address; do echo "$l" | grep -q "$w" && ok || bad "lint reports $w"; done
rm -rf "$T" "$T.snap"
# restore after a "no": tracked edit and new file removed, unrelated dirty file untouched
mk; echo dirty >> "$T/skills/other-skill/SKILL.md"
echo edit >> "$T/skills/fixture-skill/SKILL.md"; echo n > "$T/skills/fixture-skill/references/new.md"
git -C "$T" checkout -- skills/fixture-skill && git -C "$T" clean -fq -- skills/fixture-skill
[ -z "$(git -C "$T" status --porcelain -- skills/fixture-skill)" ] && grep -q '^dirty$' "$T/skills/other-skill/SKILL.md" && ok || bad "restore removes the apply and leaves unrelated work"
rm -rf "$T"
# hook counts a leftover .processing file
mk; mkdir -p "$T/skill-inbox"; printf -- '- a\n- b\n- c\n' > "$T/skill-inbox/fixture-skill.processing"
[ "$(sh "$T/bin/lesson-check.sh")" = '{"systemMessage":"3 skill outcomes pending, run /improve-skill"}' ] && ok || bad "hook counts .processing files"
rm -rf "$T"

# ---- documented commit sequence: pathspec keeps unrelated staged work out, revert is per skill
mk
G="git -C $T -c user.name=t -c user.email=t@t"
echo staged > "$T/unrelated.txt"; $G add unrelated.txt
echo edit >> "$T/skills/fixture-skill/SKILL.md"; echo edit >> "$T/skills/other-skill/SKILL.md"
$G add -- skills/fixture-skill && $G commit -qm "Improve skill: fixture-skill" -- skills/fixture-skill
$G add -- skills/other-skill && $G commit -qm "Improve skill: other-skill" -- skills/other-skill
[ "$($G show --name-only --format= HEAD~1)" = "skills/fixture-skill/SKILL.md" ] && ok || bad "commit holds only its skill"
$G diff --cached --name-only | grep -q '^unrelated.txt$' && ok || bad "unrelated staged file stays staged"
$G reset -q -- unrelated.txt  # git revert needs a clean index
$G revert --no-edit HEAD~1 >/dev/null 2>&1
! grep -q '^edit$' "$T/skills/fixture-skill/SKILL.md" && grep -q '^edit$' "$T/skills/other-skill/SKILL.md" && ok || bad "revert undoes one skill only"
rm -rf "$T" "$T.snap"

# ---- a diff that does not apply changes nothing (--recount fixes only wrong counts)
mk; printf -- '--- a/skills/fixture-skill/SKILL.md\n+++ b/skills/fixture-skill/SKILL.md\n@@ -1,3 +1,3 @@\n-no such line\n+x\n' > "$T.diff"
tn "a non-applying diff is refused" git -C "$T" apply --recount "$T.diff"
[ -z "$(git -C "$T" status --porcelain)" ] && ok || bad "a non-applying diff changes nothing"
rm -rf "$T" "$T.diff"

# ---- install (temp HOME, temp copy of the repo)
if [ -z "$(ls -A "$SRC/vendor/claude-code-owasp" 2>/dev/null)" ]; then
  printf 'SKIP install tests: vendor submodule not checked out (git submodule update --init)\n'
else
H=$(mktemp -d); R=$(mktemp -d)
cp -R "$SRC/." "$R/" 2>/dev/null; rm -rf "$R/.git" "$R/skill-inbox"
mkdir -p "$R/skills/zz-fixture" && cp "$SRC/bin/tests/fixtures/fixture-skill/SKILL.md" "$R/skills/zz-fixture/SKILL.md"
HOME=$H sh "$R/install.sh" >/dev/null 2>&1; rc=$?
[ "$rc" = 0 ] && ok || bad "install runs (exit $rc)"
[ -d "$R/skill-inbox" ] && ok || bad "install creates skill-inbox"
echo keep > "$R/skill-inbox/keep.md"; HOME=$H sh "$R/install.sh" >/dev/null 2>&1
[ "$(cat "$R/skill-inbox/keep.md")" = keep ] && ok || bad "second install keeps existing inbox files"
[ "$(grep -c 'capture-skill-outcome.sh' "$H/.claude/settings.json")" = 1 ] && ok || bad "settings allow entry added exactly once"
HOME=$H sh "$R/install.sh" --list 2>/dev/null | grep -q '^improve-skill' && ok || bad "--list shows improve-skill"
HOME=$H sh "$R/install.sh" improve-skill >/dev/null 2>&1 && bad "named install of improve-skill must be refused" || ok
rm -rf "$H" "$R"
fi

printf '%s passed, %s failed\n' "$PASS" "$FAILN"
[ "$FAILN" = 0 ]
