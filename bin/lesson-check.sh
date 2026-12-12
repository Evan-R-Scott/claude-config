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
n=$(count "$root/inbox/lessons.md" "$root/inbox/lessons.processing")
m=0
if [ -d "$root/inbox/skills" ]; then
  m=$(count "$root"/inbox/skills/*.md "$root"/inbox/skills/*.processing)
fi
msg=""
[ "$n" -ge 3 ] && msg="$n lessons pending, run /curate"
if [ "$m" -ge 3 ]; then
  [ -n "$msg" ] && msg="$msg. "
  msg="$msg$m skill outcomes pending, run /improve-skill"
fi
# Project notes: remind when this project (it has a store folder) has a saved index over 40 lines, or
# notes not curated for 30 days. Silent for a project that never ran project-init.sh.
name=$(sh "$root/bin/project-name.sh" 2>/dev/null)
store=$HOME/claude-projects
if [ -n "$name" ] && [ -d "$store/$name" ]; then
  idx=$store/$name/memory/MEMORY.md
  lines=0; [ -f "$idx" ] && lines=$(grep -c . "$idx")
  last=$(git -C "$store" log -1 --format=%ct --grep="^Curate $name\$" 2>/dev/null)
  why=
  [ "$lines" -gt 40 ] && why="index over 40 lines"
  if [ -z "$why" ] && [ -z "$last" ]; then why="never curated"
  elif [ -z "$why" ] && [ $(( $(date +%s) - last )) -gt 2592000 ]; then why="not curated for 30 days"; fi
  if [ -n "$why" ]; then
    [ -n "$msg" ] && msg="$msg. "
    msg="${msg}project notes need tidying ($why), run /curate-project"
  fi
fi
if [ -n "$msg" ]; then
  printf '{"systemMessage":"%s"}\n' "$msg"
fi
exit 0
