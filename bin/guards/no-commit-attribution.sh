#!/bin/sh
# Rule: no agent co-author or "Generated with Claude Code" line in commits or PRs.
[ "$GUARD_TOOL" = Bash ] || exit 0
text=$(cat)
printf '%s' "$text" | grep -qE '(^|[^[:alnum:]_-])(git( .*)? commit|gh pr)( |$)' || exit 0
if printf '%s' "$text" | grep -qiE 'noreply@anthropic\.com|generated with \[?claude code|co-authored-by: *claude'; then
  echo "Blocked: remove the Claude co-author / Generated with line from the commit or PR text." >&2
  exit 10
fi
