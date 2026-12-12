#!/bin/sh
# Git hook script (pre-commit with no argument, commit-msg with the message file): this repo holds
# only general material, so block text that contains a project name from the private store
# (~/claude-projects/<project>) or a word from ~/claude-projects/private-words.txt (hosts, ticket
# prefixes, anything else to keep out; a line starting with "!" exempts a name that is also an
# ordinary word). Scans added lines and file paths, or the message file. Whole words, any case; any other character
# counts as "-". Names under 4 characters and this repo's own name are skipped. Silent and passing
# when there is no store. Skip once with `git commit --no-verify`.
store=$HOME/claude-projects
[ -d "$store" ] || exit 0
norm() { tr 'A-Z' 'a-z' | tr -c 'a-z0-9\n-' '-'; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
self=$(sh "$here/project-name.sh" "$here")
words=$(
  for d in "$store"/*/; do
    n=$(basename "$d")
    case $n in _*|"$self") continue ;; esac
    [ ${#n} -ge 4 ] && printf '%s\n' "$n"
  done | norm
  [ -f "$store/private-words.txt" ] && tr -d '\r' < "$store/private-words.txt" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -Ev '^(#|!|$)' | norm
)
exempt=$([ -f "$store/private-words.txt" ] && tr -d '\r' < "$store/private-words.txt" | sed -n 's/^[[:space:]]*![[:space:]]*//p; ' | sed 's/[[:space:]]*$//' | norm)
[ -n "$words" ] || exit 0
list=$(mktemp) || exit 0
printf '%s\n' "$words" | { [ -n "$exempt" ] && grep -vxF "$exempt" || cat; } > "$list"
if [ -n "$1" ]; then text=$(grep -v '^#' "$1")
else text=$(git diff --cached --name-only --diff-filter=d; git diff --cached -U0 --no-color | grep '^+' | grep -v '^+++ '); fi
hits=$(printf '%s\n' "$text" | norm | grep -owF -f "$list")
rm -f "$list"
if [ -n "$hits" ]; then
  echo "Blocked: this repo holds general material only, but the commit has private names:" >&2
  printf '%s\n' "$hits" | sort -u | sed 's/^/  /' >&2
  echo "Remove them (a project's own facts belong in its store). If one is an ordinary word, add a line \"!word\" to ~/claude-projects/private-words.txt. --no-verify skips this check once." >&2
  exit 1
fi
exit 0
