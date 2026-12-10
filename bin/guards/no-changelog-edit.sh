#!/bin/sh
# Rule: never manually modify CHANGELOG.md.
case $(printf '%s' "$GUARD_PATH" | tr 'A-Z' 'a-z') in
  */changelog.md|changelog.md) echo "Blocked: CHANGELOG.md is not edited by hand." >&2; exit 10 ;;
esac
