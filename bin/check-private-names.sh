#!/bin/sh
# Git hook script (pre-commit with no argument, commit-msg with the message file): this repo holds
# only general material, so block text that contains a word from ~/claude-projects/private-words.txt
# (project names, hosts, ticket prefixes, anything to keep out; a line starting with "!" exempts a
# word that is also an ordinary word, "#" starts a comment). Scans added lines and file paths, or the
# message file. Whole words, any case; any other character counts as "-". Words under 4 characters
# are skipped. Silent and passing when there is no words file. Skip once with `git commit --no-verify`.
file=$HOME/claude-projects/private-words.txt
[ -f "$file" ] || exit 0
norm() { tr 'A-Z' 'a-z' | tr -c 'a-z0-9\n-' '-'; }
words=$(tr -d '\r' < "$file" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -Ev '^(#|!|$)' | norm | awk 'length >= 4')
exempt=$(tr -d '\r' < "$file" | sed -n 's/^[[:space:]]*![[:space:]]*//p; ' | sed 's/[[:space:]]*$//' | norm)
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
  echo "Remove them. If one is an ordinary word, add a line \"!word\" to ~/claude-projects/private-words.txt. --no-verify skips this check once." >&2
  exit 1
fi
exit 0
