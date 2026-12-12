#!/bin/sh
# Rule: no agent co-author or "Generated with Claude Code" line in commits or PRs.
# Only a command that itself runs a commit or PR command is checked (also behind env, time,
# timeout, sudo, a brace group, then/do, KEY=val), so text that merely mentions the phrase
# (a grep, a file being written) is not blocked. Not covered: code inside bash -c '...', commands run through xargs, and -F / --body-file message files.
[ "$GUARD_TOOL" = Bash ] || exit 0
text=$(cat)
start='(^|[;&|({]|[[:space:]](then|do|else)[[:space:]])[[:space:]]*'
wrap='((env|command|time|sudo|nohup|exec|nice)( +-[^ ]+)*|timeout( +-[^ ]+( +[A-Z]+)?)* +[0-9.]+[smhd]?|[A-Za-z_][A-Za-z0-9_]*=[^ ]*) +'
cmd='(([^ ]*/)?(git [^;&|]*commit|gh pr (create|edit|comment|merge|review))( |$)|([^ ]*/)?gh api [^;&|]*(body=|--input))'
printf '%s' "$text" | grep -qE "$start($wrap)*$cmd" || exit 0
if printf '%s' "$text" | grep -qiE 'noreply@anthropic\.com|generated with \[?claude code|co-authored-by: *(claude|copilot|cursor|codex|gemini|aider|devin)'; then
  echo "Blocked: remove the agent co-author / Generated with line from the commit or PR text." >&2
  exit 10
fi
