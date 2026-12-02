#!/bin/sh
# SessionStart hook: tell the user when 3 or more lessons or skill outcomes are pending.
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
n=$(count "$root/docs/_inbox.md" "$root/docs/_inbox.processing")
m=0
if [ -d "$root/skill-inbox" ]; then
  m=$(count "$root"/skill-inbox/*.md "$root"/skill-inbox/*.processing)
fi
msg=""
[ "$n" -ge 3 ] && msg="$n lessons pending, run /curate"
if [ "$m" -ge 3 ]; then
  [ -n "$msg" ] && msg="$msg. "
  msg="$msg$m skill outcomes pending, run /improve-skill"
fi
if [ -n "$msg" ]; then
  printf '{"systemMessage":"%s"}\n' "$msg"
fi
exit 0
