#!/usr/bin/env python3
"""PreToolUse hook: run every bin/guards/*.sh; any guard exiting 10 blocks the call.

A guard is run with `sh`, so it needs no exec bit. It gets env GUARD_TOOL and
GUARD_PATH (file or notebook path, if any), and the Bash command or the text being
written (Write, Edit, MultiEdit, NotebookEdit) on stdin. All guards share an 8 s budget (the hook's own limit is 10 s); a guard that runs out counts as failed. Guards must not start background jobs.
A guard blocks with exit 10 and a message on stderr, shown to Claude.
Exit 10 is used because sh, grep and test exit 2 on their own errors, so a
broken guard must never look like a block. Any other non-zero exit is a guard
failure: it does not block, and the hook exits 1 so the user sees the error.
To enforce a new rule, add a guard script; no settings change is needed.

Project guards: if ~/claude-projects/<project>/guards exists (project named by
bin/project-name.sh from the hook's cwd), its *.sh run the same way, with env GUARD_PROJECT.
"""
import json, os, subprocess, sys, time

start = time.time()

try:
    data = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
inp = data.get("tool_input") or {}
edits = [e.get("new_string", "") for e in inp.get("edits") or [] if isinstance(e, dict)]
text = (inp.get("command") or inp.get("content") or inp.get("new_string")
        or inp.get("new_source") or "\n".join(edits))
env = dict(os.environ, GUARD_TOOL=data.get("tool_name", ""),
           GUARD_PATH=inp.get("file_path") or inp.get("notebook_path") or "")
here = os.path.dirname(os.path.realpath(__file__))
dirs = [(os.path.join(here, "guards"), "")]
store = os.path.expanduser("~/claude-projects")
if os.path.isdir(store) and data.get("cwd"):
    try:
        p = subprocess.run(["sh", os.path.join(here, "project-name.sh"), data["cwd"]],
                           capture_output=True, text=True, timeout=2).stdout.strip()
    except subprocess.TimeoutExpired:
        p = ""
    if p:
        env["GUARD_PROJECT"] = p
        dirs.append((os.path.join(store, p, "guards"), p + ": "))
blocked, notes = [], []
for gdir, label in dirs:
    for name in sorted(os.listdir(gdir)) if os.path.isdir(gdir) else []:
        if not name.endswith(".sh"):
            continue
        left = 8 - (time.time() - start)
        if left <= 0:
            notes.append("guard %s%s skipped: time budget spent" % (label, name))
            continue
        try:
            r = subprocess.run(["sh", os.path.join(gdir, name)], input=text, env=env,
                               capture_output=True, text=True, timeout=left)
        except subprocess.TimeoutExpired:
            notes.append("guard %s%s timed out" % (label, name))
            continue
        if r.returncode == 10:
            blocked.append(label + r.stderr.strip())
        elif r.returncode != 0:
            notes.append("guard %s%s failed (exit %d): %s" % (label, name, r.returncode, r.stderr.strip()))
if notes:
    print("\n".join(notes), file=sys.stderr)
    if not blocked:
        sys.exit(1)
if blocked:
    print("\n".join(blocked), file=sys.stderr)
    sys.exit(2)
