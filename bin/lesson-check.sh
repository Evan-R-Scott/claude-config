#!/bin/sh
# SessionStart hook: tell the user when 3 or more lessons are pending.
root=$(dirname -- "$0")/..
count() { # count entry lines in the given files
  t=0
  for f in "$@"; do
    if [ -f "$f" ]; then
      c=$(grep -c '^- ' "$f" 2>/dev/null)
      t=$((t + ${c:-0}))
    fi
  done
  echo "$t"
}
n=$(count "$root/inbox/lessons.md" "$root/inbox/lessons.processing")
if [ "$n" -ge 3 ]; then
  printf '{"systemMessage":"%s lessons pending, run /curate"}\n' "$n"
fi
exit 0
