#!/bin/sh
# Rule: no agent co-author or "Generated with Claude Code" line in commits or PRs.
# Only a command that itself runs a commit or PR command is checked, so text that merely
# mentions the phrase (a grep, a file being written) is not blocked.
[ "$GUARD_TOOL" = Bash ] || exit 0
text=$(cat)
printf '%s' "$text" | grep -qE '(^|[;&|(])[[:space:]]*(env +)?([A-Za-z_][A-Za-z0-9_]*=[^ ]* +)*(git [^;&|]*commit|gh pr (create|edit|comment|merge|review))( |$)' || exit 0
if printf '%s' "$text" | grep -qiE 'noreply@anthropic\.com|generated with \[?claude code|co-authored-by: *claude'; then
  echo "Blocked: remove the Claude co-author / Generated with line from the commit or PR text." >&2
  exit 10
fi
