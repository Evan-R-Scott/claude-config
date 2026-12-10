#!/bin/sh
# Rule: no agent co-author or "Generated with Claude Code" line in commits or PRs.
[ "$GUARD_TOOL" = Bash ] || exit 0
case "$GUARD_TEXT" in
  *git*commit*|*gh*pr*) ;;
  *) exit 0 ;;
esac
if printf '%s' "$GUARD_TEXT" | grep -qiE 'co-authored-by:|generated with'; then
  echo "Blocked: remove the Co-Authored-By / Generated with line from the commit or PR text." >&2
  exit 2
fi
