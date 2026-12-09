#!/usr/bin/env python3
# Status line: estimated session cost and context fill, so you know when to /clear.
# Reads the status line JSON on stdin (https://code.claude.com/docs/en/statusline).
import json, sys

try:
    d = json.load(sys.stdin)
except ValueError:
    d = {}
cost = (d.get("cost") or {}).get("total_cost_usd") or 0
used = (d.get("context_window") or {}).get("used_percentage") or 0
print("$%.2f | %d%% context" % (cost, used))
