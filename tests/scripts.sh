#!/bin/sh
# Black-box tests for install.sh (--no-sandbox, stale skill links), bin/capture-lesson.sh,
# bin/capture-skill-outcome.sh and install-dotfiles.sh, written from their documented behavior
# (usage text, docs/README.md, dotfiles/README.md) and observed runs, not from their source.
# Run from any directory: sh tests/scripts.sh
# Needs: python3, git. Everything runs on a temporary copy of this checkout with a throwaway
# HOME under one mktemp -d folder, removed at exit; the checkout and the real HOME are never used.
# install-dotfiles.sh always runs with --no-deps (no network), and with the WSL variables unset,
# Windows folders off PATH and stub Windows tools first on PATH, so it never finds a Windows home.

SRC=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P) || exit 1
WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
# A sandboxed session shows protected-name placeholders in the repo root that cannot be copied; skip them.
mkdir "$WORK/repo" && cp -a "$SRC/." "$WORK/repo" 2>/dev/null
[ -f "$WORK/repo/install.sh" ] || exit 1
R=$WORK/repo
OUT=$WORK/out
# Start from empty inboxes (the copy may carry this machine's pending entries).
rm -rf "$R/inbox/lessons.md" "$R/inbox/lessons.processing" "$R/inbox/skills"
unset CLAUDE_CONFIG_DIR WSL_DISTRO_NAME WSL_INTEROP WSLENV
mkdir "$WORK/stub"
for t in cmd.exe powershell.exe pwsh.exe wslpath wslvar wslview; do
  printf '#!/bin/sh\nexit 1\n' >"$WORK/stub/$t" && chmod +x "$WORK/stub/$t"
done
PATH=$WORK/stub:$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/' | paste -sd: -)
export PATH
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
lesson() { run "$R/bin/capture-lesson.sh" "$@"; }
outcome() { run "$R/bin/capture-skill-outcome.sh" "$@"; }
dots() { run "$R/install-dotfiles.sh" --no-deps "$@"; }

# Listing of every path under a folder (default HOME) with file checksums and link targets.
snapshot() {
  (cd "${1:-$HOME}" 2>/dev/null && find . -print | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then echo "L $p $(readlink "$p")"
    elif [ -f "$p" ]; then echo "F $p $(cksum <"$p")"
    else echo "D $p"; fi
  done)
}
lines() { if [ -f "$1" ]; then wc -l <"$1" | tr -d ' '; else echo 0; fi; }
perms() { ls -ld "$1" 2>/dev/null | cut -c1-10; }
json() { python3 -c "import json,sys; s=json.load(open(sys.argv[1])); print($1)" "$2" 2>&1; }

# ------------------------------------------------------------ install.sh --no-sandbox

newhome
inst --no-sandbox
c="install --no-sandbox writes settings.json without a sandbox key"
v=$(json '"sandbox" in s' "$HOME/.claude/settings.json")
if [ "$rc" -eq 0 ] && [ "$v" = False ]; then ok "$c"; else fail "$c" "exit $rc, sandbox key present: $v"; fi
cp "$HOME/.claude/settings.json" "$WORK/nosandbox.json" 2>/dev/null
endhome

newhome
inst
c="plain install writes settings.json with sandbox.enabled true"
v=$(json 's.get("sandbox", {}).get("enabled")' "$HOME/.claude/settings.json")
if [ "$rc" -eq 0 ] && [ "$v" = True ]; then ok "$c"; else fail "$c" "exit $rc, sandbox.enabled: $v"; fi

c="settings.json is the same with and without --no-sandbox apart from the sandbox key"
v=$(python3 -c 'import json,sys
a=json.load(open(sys.argv[1])); b=json.load(open(sys.argv[2])); a.pop("sandbox", None)
print("same" if a == b else "differ: " + ", ".join(sorted(k for k in set(a) | set(b) if a.get(k) != b.get(k))))' \
  "$HOME/.claude/settings.json" "$WORK/nosandbox.json" 2>&1)
if [ "$v" = same ]; then ok "$c"; else fail "$c" "$v"; fi

c="capture-lesson via the installed ~/.claude/bin link writes to the repo's inbox/lessons.md"
run "$HOME/.claude/bin/capture-lesson.sh" -- 'installed link rule | why: installed path'
if [ "$rc" -eq 0 ] && grep -qF 'installed link rule | why: installed path' "$R/inbox/lessons.md" 2>/dev/null; then ok "$c"
else fail "$c" "exit $rc: $(head -2 "$OUT" | tr '\n' ' ')"; fi
rm -f "$R/inbox/lessons.md"
endhome

# ------------------------------------------------------------ install.sh stale skill links

# Links in ~/.claude/skills: gone-skill is dangling into the repo's skills/ (must go); the rest stay.
links_fixture() {
  mkdir -p "$HOME/.claude/skills" "$HOME/elsewhere/real"
  ln -s "$R/skills/gone-skill" "$HOME/.claude/skills/gone-skill"
  ln -s "$HOME/elsewhere/missing" "$HOME/.claude/skills/foreign-dangling"
  ln -s "$HOME/elsewhere/real" "$HOME/.claude/skills/foreign-valid"
  ln -s "$R/skills/plan" "$HOME/.claude/skills/plan-alias"
  ln -s "$R/skillsX/lookalike" "$HOME/.claude/skills/lookalike"
}
kept_links() {
  bad=
  for l in foreign-dangling:"$HOME/elsewhere/missing" foreign-valid:"$HOME/elsewhere/real" \
    plan-alias:"$R/skills/plan" lookalike:"$R/skillsX/lookalike"; do
    [ "$(readlink "$HOME/.claude/skills/${l%%:*}")" = "${l#*:}" ] || bad="$bad ${l%%:*}"
  done
}

c="install --dry-run removes no stale skill link and says it would remove the dangling repo one"
newhome
links_fixture
before=$(snapshot)
inst --dry-run
if [ "$before" != "$(snapshot)" ]; then fail "$c" "exit $rc, tree under HOME changed"
elif ! grep 'gone-skill' "$OUT" | grep -qi 'would'; then fail "$c" "no 'would' line naming gone-skill"
else ok "$c"; fi
endhome

newhome
links_fixture
inst
c="install removes a dangling link into the repo's skills/ folder"
if [ "$rc" -eq 0 ] && [ ! -L "$HOME/.claude/skills/gone-skill" ]; then ok "$c"; else fail "$c" "exit $rc, link still there"; fi

c="install keeps dangling links elsewhere and valid links"
kept_links
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "removed or changed:$bad"; fi
endhome

# ------------------------------------------------------------ capture-lesson.sh

newhome
I=$R/inbox/lessons.md
rm -f "$I" # the full installs above create it
c="capture-lesson creates inbox/lessons.md and appends the lesson as one line"
lesson -- 'Rule one | why: reason one'
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc: $(head -2 "$OUT" | tr '\n' ' ')"
elif [ "$(grep -vc '^#' "$I")" -ne 1 ]; then fail "$c" "file has $(grep -vc '^#' "$I") entry lines"
else case $(tail -1 "$I") in *'Rule one | why: reason one') ok "$c" ;; *) fail "$c" "line: $(tail -1 "$I")" ;; esac; fi

c="capture-lesson appends further calls in order"
lesson -- 'Rule two | why: reason two'
lesson -- 'Rule three | why: reason three'
if [ "$(grep -vc '^#' "$I")" -eq 3 ] && tail -2 "$I" | head -1 | grep -qF 'Rule two' && tail -1 "$I" | grep -qF 'Rule three'
then ok "$c"; else fail "$c" "inbox now: $(tr '\n' '/' <"$I")"; fi

# rejects CMD PATH ARGS...: CMD with each quoted argument list exits nonzero and leaves the
# folder holding PATH unchanged; the failures are listed in $bad.
rejects() {
  cmd=$1 t=$2 && shift 2
  bad=
  for args in "$@"; do
    before=$(snapshot "$(dirname "$t")")
    eval "$cmd $args"
    [ "$rc" -ne 0 ] && [ "$before" = "$(snapshot "$(dirname "$t")")" ] || bad="$bad [$args: exit $rc]"
  done
}

c="capture-lesson rejects no args and empty text, appending nothing"
rejects lesson "$I" "" "--" "-- ''" "-- '   '"
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "accepted:$bad"; fi

c="capture-lesson keeps single quotes and a leading dash intact"
bad=
for t in "it's a rule, don't 'skip' it | why: quotes" "-starts with a dash | why: dash" "--two dashes | why: dashes"; do
  lesson -- "$t"
  case $(tail -1 "$I") in *"$t") ;; *) bad="$bad [$t -> $(tail -1 "$I")]" ;; esac
done
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "changed:$bad"; fi

c="capture-lesson writes multi-line text as one line"
k=$(lines "$I")
lesson -- "$(printf 'first part\nsecond part | why: newline')"
if [ "$rc" -eq 0 ] && [ "$(lines "$I")" -eq $((k + 1)) ] && tail -1 "$I" | grep -q 'first part.*second part | why: newline'
then ok "$c"; else fail "$c" "exit $rc, added $(($(lines "$I") - k)) lines"; fi
endhome

# ------------------------------------------------------------ capture-skill-outcome.sh

newhome
O=$R/inbox/skills
c="capture-skill-outcome creates inbox/skills/<skill>.md and appends the entry"
outcome -- 'review | gap | lacked a step for X'
if [ "$rc" -eq 0 ] && [ "$(lines "$O/review.md")" -eq 1 ] && grep -qF 'review | gap | lacked a step for X' "$O/review.md"
then ok "$c"; else fail "$c" "exit $rc: $(head -2 "$OUT" | tr '\n' ' ')"; fi

c="capture-skill-outcome accepts every kind and appends each"
bad=
for k in missed false-alarm wrong-step gap other; do
  outcome -- "plan | $k | cause for $k"
  [ "$rc" -eq 0 ] && tail -1 "$O/plan.md" 2>/dev/null | grep -qF "plan | $k | cause for $k" || bad="$bad $k"
done
if [ -z "$bad" ] && [ "$(lines "$O/plan.md")" -eq 5 ]; then ok "$c"; else fail "$c" "not appended:$bad"; fi

c="capture-skill-outcome rejects bad kind, unknown skill, missing fields and no args, writing nothing"
rejects outcome "$O/x" "-- 'review | bogus | x'" "-- 'review | GAP | x'" "-- 'no-such-skill | gap | x'" \
  "-- 'review | gap'" "-- 'review | gap | '" "-- ' | gap | x'" "-- ''" "--" ""
if [ -z "$bad" ]; then ok "$c"; else fail "$c" "accepted:$bad"; fi

c="capture-skill-outcome never writes outside inbox/skills/ for a skill name with path characters"
touch "$WORK/marker"
before=$(snapshot "$O")
for s in '../review' '../../escaped' 'review/../review' '../docs/x' "$WORK/abs" '.' '..'; do
  outcome -- "$s | gap | traversal"
done
new=$(find "$WORK" -newer "$WORK/marker" -type f ! -path "$OUT" ! -path "$WORK/marker" 2>/dev/null | head -3 | tr '\n' ' ')
if [ -z "$new" ] && [ "$before" = "$(snapshot "$O")" ]; then ok "$c"; else fail "$c" "wrote: $new"; fi
endhome

# ------------------------------------------------------------ install-dotfiles.sh

newhome
c="install-dotfiles --scan on a clean copy exits 0"
dots --scan
if [ "$rc" -eq 0 ]; then ok "$c"; else fail "$c" "exit $rc: $(head -3 "$OUT" | tr '\n' ' ')"; fi

c="install-dotfiles --scan flags a planted token and the installer refuses to run"
cp "$R/dotfiles/zshrc" "$WORK/zshrc.orig"
echo "export GITHUB_TOKEN=ghp_$(printf '%036d' 7)" >>"$R/dotfiles/zshrc"
dots --scan
scan_rc=$rc
dots
if [ "$scan_rc" -eq 0 ]; then fail "$c" "--scan exit 0"
elif [ "$rc" -eq 0 ] || [ -n "$(ls -A "$HOME")" ]; then fail "$c" "installer exit $rc, HOME: $(ls -A "$HOME" | tr '\n' ' ')"
else ok "$c"; fi
cp "$WORK/zshrc.orig" "$R/dotfiles/zshrc"
endhome

newhome
dots
c="install-dotfiles links ~/.zshrc and ~/.zshenv into the repo"
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc: $(tail -3 "$OUT" | tr '\n' ' ')"
elif grep -q '/mnt/' "$OUT"; then fail "$c" "touched a Windows path: $(grep '/mnt/' "$OUT" | head -1)"
elif [ -L "$HOME/.zshrc" ] && [ "$(readlink -f "$HOME/.zshrc")" = "$(readlink -f "$R/dotfiles/zshrc")" ] &&
  [ -L "$HOME/.zshenv" ] && [ "$(readlink -f "$HOME/.zshenv")" = "$(readlink -f "$R/dotfiles/zshenv")" ]; then ok "$c"
else fail "$c" "not linked: $(ls -la "$HOME" | tr '\n' ' ')"; fi

c="install-dotfiles creates ~/.zshrc.secrets and ~/.zshrc.local with mode 600"
if [ "$(perms "$HOME/.zshrc.secrets")" = "-rw-------" ] && [ "$(perms "$HOME/.zshrc.local")" = "-rw-------" ]; then ok "$c"
else fail "$c" "secrets: $(perms "$HOME/.zshrc.secrets"), local: $(perms "$HOME/.zshrc.local")"; fi

c="install-dotfiles rerun is idempotent and keeps an edited ~/.zshrc.secrets"
echo 'export TEST_SECRET=keep-me' >>"$HOME/.zshrc.secrets"
before=$(snapshot)
dots
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc on rerun"
elif [ "$before" != "$(snapshot)" ]; then fail "$c" "tree under HOME changed on rerun"
else ok "$c"; fi
endhome

c="install-dotfiles backs up an existing real ~/.zshrc and keeps an existing ~/.zshrc.secrets"
newhome
echo "OLD-ZSHRC-MARKER" >"$HOME/.zshrc"
echo "export PRE_EXISTING=1" >"$HOME/.zshrc.secrets"
chmod 600 "$HOME/.zshrc.secrets"
dots
if [ "$rc" -ne 0 ]; then fail "$c" "exit $rc: $(tail -3 "$OUT" | tr '\n' ' ')"
elif [ ! -L "$HOME/.zshrc" ]; then fail "$c" "~/.zshrc not replaced by the link"
elif ! grep -rqs "OLD-ZSHRC-MARKER" "$HOME/.dotfiles-backups"; then fail "$c" "no backup holding the old content"
elif [ "$(cat "$HOME/.zshrc.secrets")" != "export PRE_EXISTING=1" ]; then fail "$c" "~/.zshrc.secrets was changed"
else ok "$c"; fi
endhome

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
