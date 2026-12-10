#!/bin/sh
# Rule: never write the em dash character into files; use a hyphen.
# Only file writes are checked (not Bash), so searching for or fixing existing ones stays possible.
case "$GUARD_TOOL" in Write|Edit|MultiEdit|NotebookEdit) ;; *) exit 0 ;; esac
if grep -q "$(printf '\342\200\224')"; then
  echo "Blocked: text contains an em dash. Use a hyphen (-)." >&2
  exit 10
fi
