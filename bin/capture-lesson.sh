#!/bin/sh
# Append one candidate lesson to the inbox.
# Usage: capture-lesson.sh -- '<rule> | why: <reason>'
#        capture-lesson.sh -- 'skill:<name> | <kind> | <general cause>'   (feedback on a skill)
#   kind: missed | false-alarm | wrong-step | gap | other
# Use single quotes (write a literal single quote as '\''). One line, at most 500 characters.
# State the lesson as a general class of situation, not the tool or system where it happened.
# Name no project, repo, host, ticket or path. Advice: at most 2 per session.
[ "$1" = "--" ] && shift
if [ $# -ne 1 ]; then
  echo "usage: capture-lesson.sh -- '<rule> | why: <reason>' (or 'skill:<name> | <kind> | <general cause>'); one line, single quotes, general class of situation, no project, repo, host, ticket or path names, at most 2 per session" >&2
  exit 2
fi
line=$(printf '%s' "$1" | tr '\r\n' '  ' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
if [ -z "$line" ]; then
  echo "capture-lesson: empty lesson, nothing written" >&2
  exit 1
fi
if [ "${#line}" -gt 500 ]; then
  echo "capture-lesson: lesson over 500 characters, nothing written" >&2
  exit 1
fi
case "$line" in
  skill:*)
    rest=${line#* | }
    kind=${rest%% | *}
    if [ "$rest" = "$line" ] || [ "$kind" = "$rest" ] || [ -z "${rest#* | }" ]; then
      echo "capture-lesson: expected 'skill:<name> | <kind> | <general cause>', nothing written" >&2
      exit 1
    fi
    name=${line%% | *}; name=${name#skill:}
    case "$name" in
      ''|*[!a-z0-9-]*) echo "capture-lesson: skill name must be lowercase letters, digits and hyphens, nothing written" >&2; exit 1 ;;
    esac
    d=$(dirname -- "$0")/../skills/$name
    if [ ! -f "$d/SKILL.md" ] || [ -L "$d" ]; then
      echo "capture-lesson: no editable skill '$name' in this repo, nothing written" >&2
      exit 1
    fi
    case "$kind" in
      missed|false-alarm|wrong-step|gap|other) ;;
      *) echo "capture-lesson: kind must be missed, false-alarm, wrong-step, gap or other, nothing written" >&2; exit 1 ;;
    esac ;;
esac
inbox=$(dirname -- "$0")/../inbox/lessons.md
mkdir -p -- "$(dirname -- "$inbox")" || exit 1
[ -s "$inbox" ] && [ "$(tail -c 1 "$inbox" | wc -l)" -eq 0 ] && echo >> "$inbox"
printf -- '- %s\n' "$line" >> "$inbox"
