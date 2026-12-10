#!/bin/sh
# Rule: never manually modify CHANGELOG.md.
case "$GUARD_PATH" in
  */CHANGELOG.md|CHANGELOG.md) echo "Blocked: CHANGELOG.md is not edited by hand." >&2; exit 2 ;;
esac
