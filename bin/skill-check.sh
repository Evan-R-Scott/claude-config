#!/bin/sh
# Free, deterministic checks for /improve-skill. Works for any skill; knows nothing about one.
#   skill-check.sh eligible <skill>            exit 0 if the skill may be improved, else reason on stderr, exit 1
#   skill-check.sh snapshot <file>             write a content snapshot of every dirty path in the repo
#   skill-check.sh check <skill> <snapshot>    run the checks on the applied tree; one result line each
# Result lines: PASS, FLAG (advisory, shown to the user) or FAIL (blocks). Exit 1 if any FAIL.
# Needs: sh, git, awk, grep, sed, sha-free (uses git hash-object).

# Resolve the script's physical directory first (the installed path ~/.claude/bin is a symlink), then go up one.
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P) || exit 1
ROOT=${SKILL_ROOT:-$(CDPATH= cd -- "$HERE/.." && pwd -P)} || exit 1

# Editable defaults (documented, not hard caps).
GROWTH_FLAG_LINES=0    # flag any file that grows by more than this many lines
STANDARD_TOKENS='UTF-8|UTF-16|UTF-32|SHA-1|SHA-256|SHA-384|SHA-512|ISO-8601|MD-5|X-Y|AES-128|AES-256'

EMDASH=$(printf '\342\200\224')

g() { git -C "$ROOT" -c core.quotepath=off "$@"; }

eligible() {
  n=$1
  case "$n" in
    ""|*/*|.*) echo "refused: bad skill name" >&2; return 1 ;;
  esac
  printf '%s' "$n" | grep -Eq '^[a-z0-9][a-z0-9-]*$' || { echo "refused: skill name must match [a-z0-9][a-z0-9-]*" >&2; return 1; }
  d="$ROOT/skills/$n"
  [ -L "$d" ] && { echo "refused: $n is a symlink (vendored or linked skill)" >&2; return 1; }
  [ -d "$d" ] || { echo "refused: no skill folder $n" >&2; return 1; }
  [ -f "$d/SKILL.md" ] || { echo "refused: $n has no SKILL.md" >&2; return 1; }
  if fm "$d/SKILL.md" | awk '
      /^metadata:[[:space:]]*$/ { inmeta = 1; next }
      inmeta && /^[^[:space:]]/ { inmeta = 0 }
      inmeta && /^[[:space:]]+improvable:[[:space:]]*"?false"?[[:space:]]*$/ { found = 1 }
      END { exit !found }'; then
    echo "refused: $n opts out (metadata.improvable: false)" >&2
    return 1
  fi
  return 0
}

# Frontmatter body (between the first two --- lines) of a file.
fm() { awk '{ sub(/\r$/, "") } NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1 { print }' "$1"; }

# One line per dirty path: "<hash> <path>" (hash of the file content, or DELETED).
snapshot() {
  # -z gives unquoted names (spaces, non-ASCII); a rename or copy entry is followed by its source path, skipped.
  g status --porcelain -z -uall | tr '\0' '\n' | {
    skip=0
    while IFS= read -r line; do
      if [ "$skip" = 1 ]; then skip=0; continue; fi
      st=${line%"${line#??}"}
      p=${line#???}
      case "$st" in R*|C*|?R|?C) skip=1 ;; esac
      if [ -f "$ROOT/$p" ]; then h=$(g hash-object -- "$p"); else h=DELETED; fi
      printf '%s %s\n' "$h" "$p"
    done
  } | sort
}

# Added lines of a skill since HEAD: modified files by diff, untracked files in full.
added_lines() {
  n=$1
  g diff HEAD -U0 --no-color -- "skills/$n" 2>/dev/null | grep '^+' | grep -v '^+++' | sed 's/^+//'
  g ls-files --others --exclude-standard -- "skills/$n" | while IFS= read -r f; do cat "$ROOT/$f"; echo; done
}

fail=0
res() { printf '%s %s\n' "$1" "$2"; [ "$1" = FAIL ] && fail=1; }

check() {
  n=$1
  snap=$2
  eligible "$n" 2>/dev/null || { res FAIL "eligibility: $n is not an eligible skill"; return; }
  [ -f "$snap" ] || { res FAIL "snapshot: file $snap missing"; return; }

  # 1. scope: nothing outside skills/<n>/ changed relative to the snapshot taken before the apply
  now=$(mktemp) || return
  snapshot > "$now"
  out=$(comm -13 "$snap" "$now" | while IFS= read -r l; do p=${l#* }; case "$p" in "skills/$n/"*) ;; *) printf '%s ' "$p" ;; esac; done)
  rm -f "$now"
  if [ -n "$out" ]; then res FAIL "scope: paths outside skills/$n changed: $out"; else res PASS "scope: only skills/$n/ changed"; fi

  # 2. frontmatter
  f="$ROOT/skills/$n/SKILL.md"
  if [ ! -f "$f" ]; then res FAIL "frontmatter: SKILL.md missing"; else
    nm=$(fm "$f" | sed -n 's/^name:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' | head -n 1)
    ds=$(fm "$f" | grep -c '^description:')
    if [ "$nm" != "$n" ]; then res FAIL "frontmatter: name '$nm' does not equal folder '$n'"
    elif [ "$ds" -lt 1 ]; then res FAIL "frontmatter: description missing"
    else res PASS "frontmatter: name and description present"; fi
    ver_now=$(fm "$f" | sed -n 's/^[[:space:]]*version:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' | head -n 1)
    ver_old=$(g show "HEAD:skills/$n/SKILL.md" 2>/dev/null | awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1 { print }' | sed -n 's/^[[:space:]]*version:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' | head -n 1)
    changed=$(g status --porcelain -uall -- "skills/$n" | wc -l)
    if [ -n "$ver_old" ] && [ "$changed" -gt 0 ] && [ "$ver_now" = "$ver_old" ]; then
      res FAIL "version: metadata.version is still $ver_old but the skill changed"
    elif [ -n "$ver_old" ] && [ "$changed" -gt 0 ]; then res PASS "version: bumped ($ver_old to $ver_now)"
    elif [ -n "$ver_old" ]; then res PASS "version: skill unchanged"; fi
  fi

  # 3. references (advisory)
  miss=""
  for ref in $(grep -rhoE '(references|scripts|assets)/[A-Za-z0-9._/-]+' "$ROOT/skills/$n" --include='*.md' 2>/dev/null | sed 's/[.]*$//' | sort -u); do
    [ -e "$ROOT/skills/$n/$ref" ] || miss="$miss $ref"
  done
  if [ -n "$miss" ]; then res FLAG "references: named but not found:$miss"; else res PASS "references: all named files exist"; fi

  # 4. em dash in added lines
  al=$(mktemp) || return
  added_lines "$n" > "$al"
  if grep -q "$EMDASH" "$al"; then res FAIL "style: an em dash was added (use a hyphen)"; else res PASS "style: no em dash added"; fi

  # 5. size growth (advisory)
  grow=""
  lf=$(mktemp) || return
  { g diff HEAD --name-only -- "skills/$n"; g ls-files --others --exclude-standard -- "skills/$n"; } | sort -u > "$lf"
  while IFS= read -r ff; do
    [ -n "$ff" ] || continue
    old=$(g show "HEAD:$ff" 2>/dev/null | wc -l)
    if [ -f "$ROOT/$ff" ]; then new=$(wc -l < "$ROOT/$ff"); else new=0; fi
    d=$((new - old))
    [ "$d" -gt "$GROWTH_FLAG_LINES" ] && grow="$grow $ff:$old->$new(+$d)"
  done < "$lf"
  rm -f "$lf"
  if [ -n "$grow" ]; then res FLAG "size: grew in lines:$grow (the proposal must say what it pruned)"; else res PASS "size: no file grew"; fi

  # 6. project-signal lint (advisory): things that tend to mean one project
  clean=$(mktemp) || return
  sed 's/<[^>]*>[A-Za-z0-9._-]*//g; s#~/\.claude[^ ]*##g; s#\$HOME/\.claude[^ ]*##g' "$al" > "$clean"
  sig=""
  grep -En 'https?://' "$clean" > /dev/null && sig="$sig url"
  grep -En "(^|[ (\`\"'])/[A-Za-z0-9._-]+/[A-Za-z0-9._/-]*|~/|\\$HOME|[A-Za-z]:\\\\" "$clean" > /dev/null && sig="$sig path"
  grep -En '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "$clean" > /dev/null && sig="$sig ip-address"
  grep -Eo '(^|[^A-Za-z0-9])[A-Z]{2,}-[0-9]+' "$clean" | sed 's/^[^A-Z]//' | grep -Evx "$STANDARD_TOKENS" | grep -q . && sig="$sig ticket-like-id"
  grep -En '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$clean" > /dev/null && sig="$sig email"
  grep -Eni '[A-Za-z0-9-]+\.(com|net|org|io|dev|local|internal|corp)([^A-Za-z]|$)' "$clean" > /dev/null && sig="$sig host-like-name"
  if [ -n "$sig" ]; then res FLAG "project-signal: added lines contain:$sig (judge whether each is general)"; else res PASS "project-signal: none found"; fi
  rm -f "$al" "$clean"
}

case "$1" in
  eligible) [ $# -eq 2 ] || { echo "usage: skill-check.sh eligible <skill>" >&2; exit 2; }; eligible "$2"; exit $? ;;
  snapshot) [ $# -eq 2 ] || { echo "usage: skill-check.sh snapshot <file>" >&2; exit 2; }; snapshot > "$2"; exit $? ;;
  check) [ $# -eq 3 ] || { echo "usage: skill-check.sh check <skill> <snapshot>" >&2; exit 2; }; check "$2" "$3"; exit $fail ;;
  *) echo "usage: skill-check.sh eligible <skill> | snapshot <file> | check <skill> <snapshot>" >&2; exit 2 ;;
esac
