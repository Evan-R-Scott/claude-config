#!/bin/sh
# Set up this project's private store, run once per checkout per machine (safe to repeat).
# Usage: project-init.sh
# Creates <store>/<project>/{memory,guards,bin} (the store is its own private git repo, never
# inside a project checkout or claude-config) and links each topic skill from <store>/_topics/
# into ~/.claude/skills. Prints what it did. Saved memory comes back through /curate-project.
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
store=$HOME/claude-projects
name=$(sh "$here/project-name.sh") || exit 1
[ -n "$name" ] || { echo "project-init: no project name" >&2; exit 1; }
mkdir -p "$store/$name/memory" "$store/$name/guards" "$store/$name/bin" || exit 1
[ -d "$store/.git" ] || { git -C "$store" init -q && echo "created store repo $store"; }

for t in "$store"/_topics/*/; do
  [ -d "$t" ] || continue
  n=$(basename "$t"); d=$HOME/.claude/skills/$n
  if [ -L "$d" ] && [ "$(readlink "$d")" = "${t%/}" ]; then continue; fi
  if [ -e "$d" ] || [ -L "$d" ]; then echo "skipped topic $n: a skill with that name exists"; continue; fi
  mkdir -p "$HOME/.claude/skills" && ln -s "${t%/}" "$d" && echo "linked topic skill $n"
done
echo "project: $name  store: $store/$name"
