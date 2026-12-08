#!/usr/bin/env python3
"""Write the human-typed messages of past Claude Code sessions to private chunk files.

Usage: extract.py <out-dir> [--since YYYY-MM-DD] [--include-temp] [--chunk-bytes N]
Reads ~/.claude/projects/*/*.jsonl (main sessions only). Skips project folders that look like
temp or scratch runs unless --include-temp, generated compaction summaries, and harness
wrapper blocks (system reminders, task notifications, pasted content); the text typed around
a paste is kept. Slash commands appear as "/name args". Lines are tagged [session-id date].
Replaces any earlier chunk_*.txt in <out-dir>; the folder and files are owner-only.
"""
import argparse, glob, json, os, re

WRAP = re.compile(r"<(pasted_content|system-reminder|task-notification|local-command-stdout|"
                  r"local-command-caveat|command-message|bash-stdout|bash-stderr)\b[^>]*>.*?</\1[^>]*>", re.S)
NAME = re.compile(r"<command-name>(.*?)</command-name>", re.S)
ARGS = re.compile(r"<command-args>(.*?)</command-args>", re.S)

def text_of(o):
    c = o.get("message", {}).get("content")
    if isinstance(c, list):
        c = " ".join(x.get("text", "") for x in c if isinstance(x, dict) and x.get("type") == "text")
    if not isinstance(c, str):
        return ""
    n = NAME.search(c)
    if n:
        a = ARGS.search(c)
        return f"{n.group(1).strip()} {a.group(1).strip() if a else ''}".strip()
    return WRAP.sub("", c).strip()

def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("out")
    p.add_argument("--since", default="", help="YYYY-MM-DD")
    p.add_argument("--include-temp", action="store_true")
    p.add_argument("--chunk-bytes", type=int, default=100000)
    a = p.parse_args()
    if a.since and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", a.since):
        p.error("--since must be YYYY-MM-DD")
    os.umask(0o077)
    os.makedirs(a.out, mode=0o700, exist_ok=True)
    for old in glob.glob(os.path.join(a.out, "chunk_*.txt")):
        os.remove(old)
    items = []
    for proj in sorted(glob.glob(os.path.expanduser("~/.claude/projects/*"))):
        name = os.path.basename(proj)
        if not a.include_temp and ("scratchpad" in name or name.startswith("-tmp")):
            continue
        n = 0
        for f in sorted(glob.glob(proj + "/*.jsonl")):
            sid = os.path.basename(f)[:8]
            for line in open(f, errors="replace"):
                try:
                    o = json.loads(line)
                except ValueError:
                    continue
                if o.get("type") != "user" or o.get("isSidechain") or o.get("isMeta") or o.get("isCompactSummary"):
                    continue
                t, day = text_of(o), o.get("timestamp", "")[:10]
                if not t or (a.since and day < a.since):
                    continue
                items.append(f"[{sid} {day}] {t[:1500]}")
                n += 1
        print(f"{name}: {n} messages")
    chunks, cur, size = [], [], 0
    for it in items:
        if cur and size + len(it) > a.chunk_bytes:
            chunks.append(cur)
            cur, size = [], 0
        cur.append(it)
        size += len(it) + 2
    if cur:
        chunks.append(cur)
    for k, ch in enumerate(chunks):
        path = os.path.join(a.out, f"chunk_{k}.txt")
        with open(path, "w") as fh:
            fh.write("\n\n".join(ch))
        print(path)

main()
