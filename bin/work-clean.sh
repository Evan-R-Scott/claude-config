#!/bin/sh
# Clean up finished or idle task folders under ~/claude-work, and list active ones.
#   work-clean.sh           dry run: list what --apply would delete, and the task-like folders it skips
#   work-clean.sh --count   print how many tasks are eligible
#   work-clean.sh --apply   delete the eligible tasks
#   work-clean.sh --active  list up to 5 newest active tasks of the current project
# A task is <project>/<task>/ holding a state.md with a line "status: active|done|abandoned"
# in its first 10 lines. Eligible: done or abandoned (any age), or no file changed in 14 days.
# Folders without a valid state.md, names outside [a-z0-9-], symlinks and _shared are never touched.
# See skills/rules-work-files/SKILL.md.

mode=list
case ${1:-} in
  '') ;;
  --count) mode=count ;;
  --apply) mode=apply ;;
  --active) mode=active ;;
  -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
  *) echo "usage: work-clean.sh [--count|--apply|--active]" >&2; exit 2 ;;
esac

# Safety first: nothing touches the filesystem before these checks pass.
case ${HOME:-} in
  ''|/) echo "work-clean: HOME is unset or /, refusing" >&2; exit 1 ;;
esac
root=$HOME/claude-work
if [ ! -d "$root" ]; then
  [ "$mode" = count ] && echo 0
  exit 0
fi
if [ -L "$root" ]; then echo "work-clean: $root is a symlink, refusing" >&2; exit 1; fi
rootreal=$(cd -P -- "$root" 2>/dev/null && pwd -P) || exit 1
homereal=$(cd -P -- "$HOME" 2>/dev/null && pwd -P) || exit 1
if [ "$rootreal" != "$homereal/claude-work" ]; then
  echo "work-clean: $root does not resolve under HOME, refusing" >&2
  exit 1
fi

valid() { case $1 in ''|*[!a-z0-9-]*) return 1 ;; esac; return 0; }

# realdir PATH EXPECTED: a real directory (not a symlink) that resolves to EXPECTED.
realdir() {
  [ -d "$1" ] && [ ! -L "$1" ] && [ "$(cd -P -- "$1" 2>/dev/null && pwd -P)" = "$2" ]
}

# status_of FILE: prints the status from the first 10 lines, nothing when absent or malformed.
status_of() {
  _n=0
  while [ "$_n" -lt 10 ] && IFS= read -r _l; do
    _n=$((_n + 1))
    case $_l in
      'status: active') echo active; return ;;
      'status: done') echo done; return ;;
      'status: abandoned') echo abandoned; return ;;
    esac
  done < "$1"
}

# tasks: prints the absolute path of every valid task directory, one per line.
tasks() {
  for _pd in "$rootreal"/*/; do
    _pd=${_pd%/}; _p=${_pd##*/}
    valid "$_p" || continue
    realdir "$_pd" "$rootreal/$_p" || continue
    for _td in "$_pd"/*/; do
      _td=${_td%/}; _t=${_td##*/}
      valid "$_t" || continue
      realdir "$_td" "$rootreal/$_p/$_t" || continue
      if [ -f "$_td/state.md" ] && [ ! -L "$_td/state.md" ]; then printf '%s\n' "$_td"; fi
    done
  done
}

# eligible TASKDIR: prints why (done, abandoned or idle) and returns 0 when it may be deleted.
eligible() {
  _s=$(status_of "$1/state.md")
  case $_s in
    done|abandoned) echo "$_s"; return 0 ;;
    active)
      if [ -z "$(find "$1" -type f -mtime -14 2>/dev/null | head -n 1)" ]; then echo idle; return 0; fi ;;
  esac
  return 1
}

# safe STRING: prints it with every non-printable character replaced by ?, so a folder name
# cannot forge extra lines in output a model reads.
safe() { printf '%s' "$1" | LC_ALL=C tr -c '[:print:]' '?'; }

# skipped: project folders with an invalid name, and task-like folders (they hold a state.md) that are left alone, each with the reason.
skipped() {
  for _pd in "$rootreal"/*/; do
    _pd=${_pd%/}; _p=${_pd##*/}
    valid "$_p" || { printf '%s: %s\n' "skipped (project name must use only a-z 0-9 -)" "$(safe "$_pd")"; continue; }
    realdir "$_pd" "$rootreal/$_p" || continue
    for _td in "$_pd"/*/; do
      _td=${_td%/}; _t=${_td##*/}
      [ "$_t" = _shared ] && continue
      [ -e "$_td/state.md" ] || continue
      if [ -L "$_td" ]; then printf '%s: %s\n' "skipped (symlink)" "$(safe "$_td")"; continue; fi
      if ! valid "$_t"; then printf '%s: %s\n' "skipped (name must use only a-z 0-9 -)" "$(safe "$_td")"; continue; fi
      if [ -L "$_td/state.md" ] || [ ! -f "$_td/state.md" ]; then printf '%s: %s\n' "skipped (state.md is not a regular file)" "$(safe "$_td")"; continue; fi
      [ -n "$(status_of "$_td/state.md")" ] || printf '%s: %s\n' "skipped (no valid status line)" "$(safe "$_td")"
    done
  done
}

# project: the current project name (main checkout, so worktrees share it), else the folder name.
project() {
  _c=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || _c=
  if [ -n "$_c" ]; then
    _b=${_c##*/}
    if [ "$_b" = .git ]; then _d=${_c%/*}; _b=${_d##*/}; else _b=${_b%.git}; fi
  else
    _b=${PWD##*/}
  fi
  printf '%s' "$_b" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9-' '-'
}

if [ "$mode" = active ]; then
  p=$(project)
  valid "$p" || exit 0
  pd=$rootreal/$p
  realdir "$pd" "$pd" || exit 0
  set --
  for td in "$pd"/*/; do
    td=${td%/}; t=${td##*/}
    valid "$t" && realdir "$td" "$pd/$t" && [ -f "$td/state.md" ] && [ ! -L "$td/state.md" ] || continue
    [ "$(status_of "$td/state.md")" = active ] && set -- "$@" "$td/state.md"
  done
  [ $# -gt 0 ] || exit 0
  ls -t -- "$@" | head -n 5 | while IFS= read -r f; do
    d=${f%/state.md}
    printf -- '- %s: %s\n' "${d##*/}" "$f"
  done
  exit 0
fi

n=0
failed=0
while IFS= read -r td; do
  [ -n "$td" ] || continue
  why=$(eligible "$td") || continue
  n=$((n + 1))
  case $mode in
    list) printf 'would delete (%s): %s\n' "$why" "$td" ;;
    apply)
      case $td in
        "$rootreal"/?*/?*)
          [ -e "$td" ] || { n=$((n - 1)); continue; }
          if rm -rf -- "$td" 2>/dev/null && [ ! -e "$td" ]; then printf 'deleted (%s): %s\n' "$why" "$td"
          else failed=$((failed + 1)); printf 'FAILED to delete (%s): %s\n' "$why" "$td"; fi ;;
      esac ;;
  esac
done <<EOT
$(tasks)
EOT

case $mode in
  count) echo "$n" ;;
  list) skipped; echo "$n task(s) eligible. Run with --apply to delete them." ;;
  apply)
    echo "deleted $((n - failed)) task(s)."
    [ "$failed" -eq 0 ] || { echo "$failed task(s) could not be deleted." >&2; exit 1; } ;;
esac
