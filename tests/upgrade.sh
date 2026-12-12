#!/bin/sh
# Black-box tests for install.sh: sandbox write protection of the repo's own files and skill links,
# written from the documented behavior (install.sh --help, docs/README.md) and observed runs,
# not from the installer's source.
# Run from any directory: sh tests/upgrade.sh
# Needs: python3, git. Everything runs on a temporary copy of this checkout (made a git repo with
# one commit) with a throwaway HOME under one mktemp -d folder, removed at exit; the checkout and
# the real HOME are never used.

SRC=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P) || exit 1
WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
# A sandboxed session shows protected-name placeholders in the repo root that cannot be copied; skip them.
mkdir "$WORK/repo" && cp -a "$SRC/." "$WORK/repo" 2>/dev/null
[ -f "$WORK/repo/install.sh" ] || exit 1
R=$(cd "$WORK/repo" && pwd -P) || exit 1
OUT=$WORK/out
# A fresh git repo with one commit, without this machine's local data or the submodule's git link.
rm -rf "$R/.git" "$R"/vendor/*/.git "$R/inbox"
(cd "$R" && git init -q && git add -A && git -c user.name=test -c user.email=test@example.invalid \
  -c core.hooksPath=/dev/null commit -qm init --no-verify) >/dev/null 2>&1 || exit 1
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

# Listing of every path under a folder (default HOME) with file checksums and link targets.
snapshot() {
  (cd "${1:-$HOME}" 2>/dev/null && find . -print | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then echo "L $p $(readlink "$p")"
    elif [ -f "$p" ]; then echo "F $p $(cksum <"$p")"
    else echo "D $p"; fi
  done)
}
settings() { echo "$HOME/.claude/settings.json"; }

# sandbox.py SETTINGS MODE [ARGS]: checks the sandbox block of SETTINGS, prints the problems.
#   absent                   there is no sandbox key
#   protected REPO           denyWrite holds every REPO path, no duplicates in denyWrite or allowWrite
#   keeps REPO DENY ALLOW..  as protected, and the user's own DENY and ALLOW entries are kept
#   shared REPO SHARED       as protected, and the block equals SHARED's apart from denyWrite
cat >"$WORK/sandbox.py" <<'EOF'
import json, sys
path, mode, args = sys.argv[1], sys.argv[2], sys.argv[3:]
try:
    s = json.load(open(path))
except Exception as e:
    print("not valid JSON: %s" % e); sys.exit(1)
if mode == "absent":
    if "sandbox" in s:
        print("sandbox key present"); sys.exit(1)
    sys.exit(0)
errs = []
fs = (s.get("sandbox") or {}).get("filesystem") or {}
deny, allow = fs.get("denyWrite") or [], fs.get("allowWrite") or []
for name, l in (("denyWrite", deny), ("allowWrite", allow)):
    if len(l) != len(set(l)):
        errs.append("duplicate entry in %s" % name)
root = args.pop(0)
for p in ("bin", "skills", "dotfiles", "vendor", ".git", "CLAUDE.md", "settings.shared.json", "install.sh", "install-dotfiles.sh"):
    if root + "/" + p not in deny:
        errs.append("denyWrite lacks %s/%s" % (root, p))
if mode == "keeps":
    if args[0] not in deny:
        errs.append("user denyWrite %s lost" % args[0])
    for a in args[1:]:
        if a not in allow:
            errs.append("user allowWrite %s lost" % a)
elif mode == "shared":
    want = json.load(open(args[0])).get("sandbox")
    got = json.loads(json.dumps(s.get("sandbox")))
    got.get("filesystem", {}).pop("denyWrite", None)
    got["filesystem"]["allowWrite"] = [x for x in got["filesystem"].get("allowWrite", []) if not x.endswith("/inbox")]
    if got != want:
        errs.append("sandbox block differs from the shared one apart from denyWrite")
print("; ".join(errs))
sys.exit(1 if errs else 0)
EOF
sandbox_ok() { why=$(python3 "$WORK/sandbox.py" "$(settings)" "$@" 2>&1); }

# ------------------------------------------------------------ A. sandbox write protection

newhome
inst
c="full install into an empty HOME protects the repo's bin, skills, dotfiles, shared settings and installers"
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc: $(tail -3 "$OUT" | tr '\n' ' ')"
elif sandbox_ok protected "$R"; then ok "$c"; else fail "$c" "$why"; fi

c="first full install into an empty HOME does not claim the user changed their settings"
if grep -q 'keeps its own value' "$OUT"; then fail "$c" "$(grep 'keeps its own value' "$OUT" | head -3 | tr '\n' ' ')"; else ok "$c"; fi

c="second full install leaves settings.json unchanged (no duplicate denyWrite entries)"
cp "$(settings)" "$WORK/settings.first" 2>/dev/null
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc on second run"
elif ! cmp -s "$WORK/settings.first" "$(settings)"; then fail "$c" "settings.json changed on second run"
elif ! sandbox_ok protected "$R"; then fail "$c" "$why"
else ok "$c"; fi

c="second full install does not claim the user changed their settings and says 'settings: unchanged'"
if grep -q 'keeps its own value' "$OUT"; then fail "$c" "$(grep 'keeps its own value' "$OUT" | head -3 | tr '\n' ' ')"
elif ! grep -q 'settings: unchanged' "$OUT"; then fail "$c" "no 'settings: unchanged' line"
else ok "$c"; fi

c="allowWrite holds the repo's inbox folder exactly once after two installs, beside ~/claude-work"
why=$(python3 - "$(settings)" "$R/inbox" <<'EOF'
import json, sys
s = json.load(open(sys.argv[1]))
allow = ((s.get("sandbox") or {}).get("filesystem") or {}).get("allowWrite") or []
errs = []
if allow.count(sys.argv[2]) != 1:
    errs.append("%s appears %d times" % (sys.argv[2], allow.count(sys.argv[2])))
if "~/claude-work" not in allow:
    errs.append("~/claude-work missing")
print("; ".join(errs) + (" in %s" % allow if errs else ""))
EOF
)
if [ -z "$why" ]; then ok "$c"; else fail "$c" "$why"; fi

c="permissions: no allow rule runs cost-report.py; ask holds exactly the four push and merge rules among git/gh"
why=$(python3 - "$(settings)" <<'EOF'
import json, sys
p = json.load(open(sys.argv[1])).get("permissions") or {}
errs = []
cost = [a for a in p.get("allow") or [] if "cost-report.py" in a]
if cost:
    errs.append("allow has %s" % cost)
want = ["Bash(gh pr merge *)", "Bash(git -C * push *)", "Bash(git -c * push *)", "Bash(git push *)"]
got = sorted(a for a in p.get("ask") or [] if a.startswith(("Bash(git ", "Bash(gh ")))
if got != want:
    errs.append("ask git/gh rules are %s" % got)
print("; ".join(errs))
EOF
)
if [ -z "$why" ]; then ok "$c"; else fail "$c" "$why"; fi

# ------------------------------------------------------------------------ C. skill links

c="full install links every repo skill folder with a SKILL.md, the four rules skills included"
miss=
for s in "$R"/skills/*/SKILL.md; do
  d=$(basename "$(dirname "$s")")
  [ "$(readlink -f "$HOME/.claude/skills/$d")" = "$(readlink -f "$R/skills/$d")" ] || miss="$miss $d"
done
for d in rules-workflow rules-testing rules-communication rules-work-files; do
  [ -f "$HOME/.claude/skills/$d/SKILL.md" ] || miss="$miss $d(SKILL.md)"
done
if [ -z "$miss" ]; then ok "$c"; else fail "$c" "not linked:$miss"; fi

c="a skill folder added to the repo later is linked by the next install"
mkdir "$R/skills/zz-added-later"
printf -- '---\nname: zz-added-later\ndescription: test skill.\n---\nBody.\n' >"$R/skills/zz-added-later/SKILL.md"
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc: $(tail -3 "$OUT" | tr '\n' ' ')"
elif [ "$(readlink -f "$HOME/.claude/skills/zz-added-later")" = "$R/skills/zz-added-later" ]; then ok "$c"
else fail "$c" "~/.claude/skills/zz-added-later is not a link to the new folder"; fi
rm -rf "$R/skills/zz-added-later"
endhome

c="--no-sandbox install has no sandbox key"
newhome
inst --no-sandbox
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc"
elif sandbox_ok absent; then ok "$c"; else fail "$c" "$why"; fi
endhome

c="a user's own sandbox denyWrite and allowWrite entries are kept, repo paths added without duplicates"
newhome
mkdir -p "$HOME/.claude"
cat >"$(settings)" <<'EOF'
{"sandbox": {"enabled": true, "filesystem": {
  "denyWrite": ["/srv/user-protected"],
  "allowWrite": ["~/user-scratch", "/srv/user-data"]}}}
EOF
inst
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc"
elif sandbox_ok keeps "$R" /srv/user-protected "~/user-scratch" /srv/user-data; then ok "$c"
else fail "$c" "$why"; fi
endhome

c="a user's own different sandbox block makes the install say the user's own value was kept"
newhome
mkdir -p "$HOME/.claude"
echo '{"sandbox": {"enabled": true, "filesystem": {"allowWrite": ["/srv/user-only"]}}}' >"$(settings)"
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc"
elif grep 'keeps its own value' "$OUT" | grep -q sandbox; then ok "$c"
else fail "$c" "no 'note:' line mentions sandbox: $(grep 'keeps its own value' "$OUT" | tr '\n' ' ')"; fi
endhome

c="settings.json without a sandbox key gets the full shared sandbox block plus denyWrite"
newhome
mkdir -p "$HOME/.claude"
echo '{"model": "opus"}' >"$(settings)"
inst
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc"
elif sandbox_ok shared "$R" "$R/settings.shared.json"; then ok "$c"; else fail "$c" "$why"; fi
endhome

c="--dry-run leaves an existing settings.json (sandbox block without denyWrite) unchanged"
newhome
mkdir -p "$HOME/.claude"
echo '{"sandbox": {"enabled": true, "filesystem": {"allowWrite": ["~/x"]}}}' >"$(settings)"
before=$(snapshot)
inst --dry-run
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc"
elif [ "$before" != "$(snapshot)" ]; then fail "$c" "tree under HOME changed"
else ok "$c"; fi
endhome

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
