#!/bin/sh
# Append one skill outcome to that skill's inbox.
# Usage: capture-skill-outcome.sh -- '<skill> | <kind> | <general cause>'
#   kind: missed | false-alarm | wrong-step | gap | other
# Merged into the skill by /improve-skill. One line, at most 500 characters, no project names.
[ "$1" = "--" ] && shift
if [ $# -ne 1 ]; then
  echo "usage: capture-skill-outcome.sh -- '<skill> | <kind> | <general cause>'" >&2
  exit 2
fi
line=$(printf '%s' "$1" | tr '\r\n' '  ' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
if [ -z "$line" ]; then
  echo "capture-skill-outcome: empty entry, nothing written" >&2
  exit 1
fi
if [ "${#line}" -gt 500 ]; then
  echo "capture-skill-outcome: entry over 500 characters, nothing written" >&2
  exit 1
fi
# Split on the first two " | " only, so a pipe inside the cause is kept.
skill=${line%% | *}
rest=${line#* | }
if [ "$rest" = "$line" ]; then
  echo "capture-skill-outcome: expected '<skill> | <kind> | <general cause>', nothing written" >&2
  exit 1
fi
kind=${rest%% | *}
cause=${rest#* | }
if [ "$cause" = "$rest" ] || [ -z "$cause" ]; then
  echo "capture-skill-outcome: expected '<skill> | <kind> | <general cause>', nothing written" >&2
  exit 1
fi
case "$kind" in
  missed|false-alarm|wrong-step|gap|other) ;;
  *) echo "capture-skill-outcome: kind must be missed, false-alarm, wrong-step, gap or other, nothing written" >&2; exit 1 ;;
esac
# Physical directory first (the installed path ~/.claude/bin is a symlink), then up one.
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P) || exit 1
sh "$here/skill-check.sh" eligible "$skill" || { echo "capture-skill-outcome: nothing written" >&2; exit 1; }
root=$(CDPATH= cd -- "$here/.." && pwd -P) || exit 1
dir=${SKILL_ROOT:-$root}/inbox/skills
mkdir -p "$dir" || exit 1
printf -- '- %s | %s | %s\n' "$skill" "$kind" "$cause" >> "$dir/$skill.md"
