#!/bin/sh
# Rule: never write the em dash character; use a hyphen.
case "$GUARD_TEXT" in
  *—*) echo "Blocked: text contains an em dash. Use a hyphen (-)." >&2; exit 2 ;;
esac
