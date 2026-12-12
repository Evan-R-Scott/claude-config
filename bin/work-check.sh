#!/bin/sh
# SessionStart hook: tell the model where working files live, which tasks of this project are active,
# and when finished or idle tasks are waiting for cleanup. Plain text on stdout; silent when idle.
# See skills/rules-work-files/SKILL.md.
clean=$(dirname -- "$0")/work-clean.sh
[ -x "$clean" ] || exit 0
active=$("$clean" --active 2>/dev/null)
n=$("$clean" --count 2>/dev/null)
case $n in ''|*[!0-9]*) n=0 ;; esac
if [ -z "$active" ] && [ "$n" -eq 0 ]; then exit 0; fi
printf 'Work files: %s/claude-work\n' "$HOME"
[ -n "$active" ] && printf 'Active tasks for this project, newest first:\n%s\n' "$active"
[ "$n" -gt 0 ] && printf '%s task(s) eligible for cleanup (done, abandoned or idle 14+ days): run ~/.claude/bin/work-clean.sh\n' "$n"
exit 0
