#!/bin/sh
# Black-box tests for install.sh and bin/work-clean.sh, written only from their documented
# behavior (script headers, docs/README.md, docs/guide/how-it-works.md).
# Run from any directory: sh tests/install.sh
# Needs: python3, GNU touch/date (Linux, WSL). install.sh runs from a temporary copy of this
# checkout, so the checkout itself is never changed; the vendored submodule must already be
# checked out for the full install to work offline.
# Every case uses a throwaway HOME made with mktemp -d and removed afterwards.

SRC=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P) || exit 1
WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
# A sandboxed session shows protected-name placeholders in the repo root that cannot be copied; skip them.
mkdir "$WORK/repo" && cp -a "$SRC/." "$WORK/repo" 2>/dev/null
[ -f "$WORK/repo/install.sh" ] || exit 1
R=$WORK/repo
OUT=$WORK/out
unset CLAUDE_CONFIG_DIR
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

# Run a script from inside the throwaway HOME, no stdin; output to $OUT, status in $rc.
run() { (cd "$HOME" && "$@") </dev/null >"$OUT" 2>&1; rc=$?; }
inst() { run "$R/install.sh" "$@"; }
wclean() { run "$R/bin/work-clean.sh" "$@"; }

# Listing of every path under HOME with file checksums and link targets.
snapshot() {
  (cd "$HOME" && find . -print | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then echo "L $p $(readlink "$p")"
    elif [ -f "$p" ]; then echo "F $p $(cksum <"$p")"
    else echo "D $p"; fi
  done)
}

# Same real path as the repo file means it is linked into the repo, not copied.
links_to_repo() { [ -e "$HOME/.claude/$1" ] && [ "$(readlink -f "$HOME/.claude/$1")" = "$(readlink -f "$R/$1")" ]; }

# check.py RESULT [SPEC...]: RESULT is a JSON object with no duplicate permission entries or
# hooks, and holds every key, permission entry and hook of each SPEC.
cat >"$WORK/check.py" <<'EOF'
import json, sys
def load(p):
    with open(p) as f:
        return json.load(f)
def hooks(s):
    out = []
    for ev, groups in (s.get("hooks") or {}).items():
        for g in groups:
            for h in g.get("hooks", []):
                out.append((ev, g.get("matcher", ""), h.get("command")))
    return out
errs = []
try:
    res = load(sys.argv[1])
except Exception as e:
    print("not valid JSON: %s" % e); sys.exit(1)
if not isinstance(res, dict):
    print("not a JSON object"); sys.exit(1)
perms = res.get("permissions") or {}
for k, v in perms.items():
    if isinstance(v, list) and len(v) != len(set(json.dumps(x) for x in v)):
        errs.append("duplicate entry in permissions.%s" % k)
t = hooks(res)
if len(t) != len(set(t)):
    errs.append("duplicate hook")
for p in sys.argv[2:]:
    spec = load(p)
    for k, v in spec.items():
        if k == "permissions":
            for kind, items in v.items():
                if isinstance(items, list):
                    for i in items:
                        if i not in (perms.get(kind) or []):
                            errs.append("missing permissions.%s %s" % (kind, i))
                elif perms.get(kind) != items:
                    errs.append("permissions.%s differs" % kind)
        elif k == "hooks":
            for x in hooks(spec):
                if x not in t:
                    errs.append("missing hook %s" % (x,))
        elif k == "sandbox":
            got = json.loads(json.dumps(res.get(k)))
            if isinstance(got, dict):
                fsx = got.get("filesystem", {})
                fsx.pop("denyWrite", None)  # added by the installer for the repo's own files
                fsx["allowWrite"] = [x for x in fsx.get("allowWrite", []) if not x.endswith("/inbox")]
            if got != v:
                errs.append("key %s differs" % k)
        elif res.get(k) != v:
            errs.append("key %s differs" % k)
print("; ".join(errs))
sys.exit(1 if errs else 0)
EOF
settings_ok() { why=$(python3 "$WORK/check.py" "$@" 2>&1); }

# ---------------------------------------------------------------- install.sh

c="install --dry-run in an empty HOME creates nothing"
newhome
inst --dry-run
left=$(cd "$HOME" && find . -mindepth 1 | head -3 | tr '\n' ' ')
if [ -z "$left" ]; then ok "$c"; else fail "$c" "exit $rc, created: $left"; fi
endhome

c="install --dry-run leaves an existing ~/.claude unchanged"
newhome
mkdir -p "$HOME/.claude"
echo "old claude md" >"$HOME/.claude/CLAUDE.md"
echo '{"model": "opus"}' >"$HOME/.claude/settings.json"
before=$(snapshot)
inst --dry-run
if [ "$before" = "$(snapshot)" ]; then ok "$c"; else fail "$c" "exit $rc, tree under HOME changed"; fi
endhome

newhome
inst
c="full install into an empty HOME exits 0"
if [ "$rc" -eq 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(tail -3 "$OUT" | tr '\n' ' ')"; fi

c="full install links CLAUDE.md, bin and every skill into ~/.claude"
miss=
[ -L "$HOME/.claude/CLAUDE.md" ] && links_to_repo CLAUDE.md || miss="$miss CLAUDE.md"
for p in skills/rules-work-files/SKILL.md \
  bin/work-clean.sh bin/work-check.sh bin/capture-lesson.sh bin/capture-skill-outcome.sh \
  bin/lesson-check.sh bin/guard.py bin/statusline.py bin/cost-report.py; do
  links_to_repo "$p" || miss="$miss $p"
done
for s in "$R"/skills/*/SKILL.md; do
  p=skills/$(basename "$(dirname "$s")")/SKILL.md
  links_to_repo "$p" || miss="$miss $p"
done
if [ -z "$miss" ]; then ok "$c"; else fail "$c" "not linked:$miss"; fi

c="full install writes a valid settings.json holding all shared settings"
if settings_ok "$HOME/.claude/settings.json" "$R/settings.shared.json"; then ok "$c"; else fail "$c" "$why"; fi

c="second full install is idempotent (settings.json unchanged, no duplicates, links kept)"
cp "$HOME/.claude/settings.json" "$WORK/settings.first" 2>/dev/null
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc on second run"
elif ! cmp -s "$WORK/settings.first" "$HOME/.claude/settings.json"; then fail "$c" "settings.json changed on second run"
elif ! settings_ok "$HOME/.claude/settings.json" "$R/settings.shared.json"; then fail "$c" "$why"
elif ! links_to_repo CLAUDE.md; then fail "$c" "CLAUDE.md link lost"
else ok "$c"; fi
endhome

c="existing user keys, permissions and hooks survive the merge"
newhome
mkdir -p "$HOME/.claude"
cat >"$WORK/user.json" <<'EOF'
{
  "model": "opus",
  "env": {"USER_TEST_VAR": "1"},
  "permissions": {
    "allow": ["Bash(user-tool *)"],
    "deny": ["Read(~/user-secret)"],
    "ask": ["Bash(user-ask *)"],
    "defaultMode": "acceptEdits"
  },
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": "/usr/bin/true user-session-hook"}]}
    ],
    "Stop": [
      {"hooks": [{"type": "command", "command": "/usr/bin/true user-stop-hook"}]}
    ]
  }
}
EOF
cp "$WORK/user.json" "$HOME/.claude/settings.json"
inst
if settings_ok "$HOME/.claude/settings.json" "$WORK/user.json" "$R/settings.shared.json"; then ok "$c"; else fail "$c" "exit $rc; $why"; fi
endhome

c="a local value of a shared setting (bashOutputMaxChars) survives the merge"
newhome
mkdir -p "$HOME/.claude"
echo '{"bashOutputMaxChars": 5000}' >"$HOME/.claude/settings.json"
inst
v=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("bashOutputMaxChars"))' "$HOME/.claude/settings.json" 2>&1)
if [ "$v" = 5000 ]; then ok "$c"; else fail "$c" "exit $rc, value now: $v"; fi
endhome

c="invalid JSON in an existing settings.json is left untouched"
newhome
mkdir -p "$HOME/.claude"
printf '{ "model": "opus", \n' >"$HOME/.claude/settings.json"
cp "$HOME/.claude/settings.json" "$WORK/bad.json"
inst
if cmp -s "$WORK/bad.json" "$HOME/.claude/settings.json"; then ok "$c"; else fail "$c" "exit $rc, settings.json was changed"; fi
endhome

c="a replaced CLAUDE.md is backed up under ~/.claude/backups and the path printed"
newhome
mkdir -p "$HOME/.claude"
echo "OLD-CLAUDE-MD-MARKER" >"$HOME/.claude/CLAUDE.md"
inst
if ! links_to_repo CLAUDE.md; then fail "$c" "exit $rc, CLAUDE.md not replaced by the link"
elif ! grep -rqs "OLD-CLAUDE-MD-MARKER" "$HOME/.claude/backups"; then fail "$c" "no backup holding the old content"
elif ! grep -q ".claude/backups" "$OUT"; then fail "$c" "backup path not printed"
else ok "$c"; fi
endhome

# ------------------------------------------------------------- work-clean.sh

# mktask DIR AGE_DAYS STATE_CONTENT: a task folder whose files and folder are AGE_DAYS old.
mktask() {
  mkdir -p "$1"
  printf '%s' "$3" >"$1/state.md"
  echo "based_on: none" >"$1/notes-1.md"
  find "$1" -exec touch -h -d "@$(($(date +%s) - $2 * 86400))" {} +
}
age() { touch -h -d "@$(($(date +%s) - $1 * 86400))" "$2"; }

fixture() {
  W=$HOME/claude-work
  P=$W/proj
  # eligible
  mktask "$P/done-task" 0 "# Task
status: done
goal: x
"
  mktask "$P/abandoned-task" 0 "status: abandoned
"
  mktask "$P/idle-active" 20 "status: active
"
  mktask "$W/proj2/done-two" 0 "status: done
"
  # active, not idle
  mktask "$P/fresh-active" 0 "status: active
"
  mktask "$P/ten-days" 10 "status: active
"
  mktask "$P/recent-file" 20 "status: active
"
  echo "based_on: none" >"$P/recent-file/review-1.md"
  age 20 "$P/recent-file"
  # never touched
  mktask "$P/_shared" 20 "status: done
"
  mktask "$P/no-state" 20 "x
"
  rm "$P/no-state/state.md"
  mktask "$P/bad-status" 20 "status: finished
"
  mktask "$P/trailing-space" 20 "$(printf 'status: done \nx')"
  mktask "$P/late-status" 20 "1
2
3
4
5
6
7
8
9
10
status: done
"
  mktask "$P/Bad_Name" 0 "status: done
"
  mktask "$HOME/outside/target" 0 "status: done
"
  ln -s "$HOME/outside/target" "$P/link-task"
  mktask "$HOME/outside/proj3/done-three" 0 "status: done
"
  ln -s "$HOME/outside/proj3" "$W/linkproj"
}

c="work-clean default run deletes nothing"
newhome
fixture
before=$(snapshot)
wclean
if [ "$before" = "$(snapshot)" ]; then ok "$c"; else fail "$c" "exit $rc, tree under HOME changed"; fi

c="work-clean default run lists the eligible tasks"
miss=
for t in done-task abandoned-task idle-active done-two; do grep -q "$t" "$OUT" || miss="$miss $t"; done
if [ -z "$miss" ]; then ok "$c"; else fail "$c" "not listed:$miss"; fi

c="work-clean default run lists skipped folders holding a state.md (bad name, bad status line)"
miss=
for t in Bad_Name bad-status; do grep -q "$t" "$OUT" || miss="$miss $t"; done
if [ -z "$miss" ]; then ok "$c"; else fail "$c" "not listed:$miss"; fi
endhome

newhome
fixture
wclean --apply
c="work-clean --apply deletes done, abandoned and 14-day idle tasks"
left=
for t in proj/done-task proj/abandoned-task proj/idle-active proj2/done-two; do
  [ -e "$W/$t" ] && left="$left $t"
done
if [ -z "$left" ]; then ok "$c"; else fail "$c" "exit $rc, still there:$left"; fi

c="work-clean --apply keeps active tasks, _shared and folders without a valid status line"
gone=
for t in fresh-active ten-days recent-file _shared no-state bad-status trailing-space late-status; do
  [ -f "$P/$t/notes-1.md" ] || gone="$gone $t"
done
if [ -z "$gone" ]; then ok "$c"; else fail "$c" "exit $rc, deleted:$gone"; fi

c="work-clean --apply skips a folder with an invalid name"
if [ -f "$P/Bad_Name/state.md" ]; then ok "$c"; else fail "$c" "Bad_Name was deleted"; fi

c="work-clean --apply skips a symlinked task folder and its target"
if [ -L "$P/link-task" ] && [ -f "$HOME/outside/target/state.md" ]; then ok "$c"
else fail "$c" "link or its target was deleted"; fi

c="work-clean --apply deletes nothing through a symlinked project folder"
if [ -L "$W/linkproj" ] && [ -f "$HOME/outside/proj3/done-three/state.md" ]; then ok "$c"
else fail "$c" "link or a task under its target was deleted"; fi
endhome

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
