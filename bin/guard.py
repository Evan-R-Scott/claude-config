#!/usr/bin/env python3
"""PreToolUse hook: run every bin/guards/*.sh; any guard exiting 2 blocks the call.

A guard sees env GUARD_TOOL, GUARD_PATH (file path, if any) and GUARD_TEXT
(Bash command, or the text being written). Its stderr is shown to Claude.
To enforce a new rule, add a guard script; no settings change is needed.
"""
import json, os, subprocess, sys

try:
    data = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
inp = data.get("tool_input") or {}
text = inp.get("command") or inp.get("content") or inp.get("new_string") or ""
env = dict(os.environ, GUARD_TOOL=data.get("tool_name", ""),
           GUARD_PATH=inp.get("file_path", ""), GUARD_TEXT=text)
gdir = os.path.join(os.path.dirname(os.path.realpath(__file__)), "guards")
msgs = []
for name in sorted(os.listdir(gdir)) if os.path.isdir(gdir) else []:
    p = os.path.join(gdir, name)
    if name.endswith(".sh") and os.access(p, os.X_OK):
        r = subprocess.run([p], env=env, capture_output=True, text=True)
        if r.returncode == 2:
            msgs.append(r.stderr.strip())
if msgs:
    print("\n".join(msgs), file=sys.stderr)
    sys.exit(2)
