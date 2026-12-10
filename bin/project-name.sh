#!/bin/sh
# Print the project name for a directory (default: the current one): the main checkout's folder
# name, so worktrees share it, else the folder name; lowercase, characters outside a-z 0-9 - become "-".
# Usage: project-name.sh [dir]
cd -- "${1:-.}" 2>/dev/null || exit 1
c=$(git rev-parse --git-common-dir 2>/dev/null) && c=$(cd -- "$c" && pwd -P) || c=
if [ -n "$c" ]; then
  b=${c##*/}
  if [ "$b" = .git ]; then d=${c%/*}; b=${d##*/}; else b=${b%.git}; fi
else
  b=${PWD##*/}
fi
printf '%s' "$b" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9-' '-'
