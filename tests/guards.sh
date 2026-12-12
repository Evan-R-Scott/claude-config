#!/bin/sh
# Black-box tests for the PreToolUse hook bin/guard.py, written from the stated
# rules in CLAUDE.md (no em dash; no agent co-author or "Generated with Claude
# Code" line in commits or PR descriptions), not from the guard code.
# Contract: a tool-call JSON payload on stdin; exit 2 blocks, exit 0 allows;
# bad JSON must not block. Expected "!2" means any exit except 2.
# Usage: sh tests/guards.sh   (from any directory)
set -u

here=$(cd "$(dirname "$0")" && pwd)
hook="$here/../bin/guard.py"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

WORK="$work" python3 - <<'PYEOF' || { echo "FAIL could not build payloads"; exit 1; }
import json, os

work = os.environ["WORK"]
EM = "\u2014"   # em dash
EN = "\u2013"   # en dash
ROBOT = "\U0001F916"
GEN = "Generated with Claude Code"
GEN_MD = ROBOT + " Generated with [Claude Code](https://claude.com/claude-code)"
GEN_MD2 = "Generated with [Claude Code](https://claude.ai/code)"
CO = "Co-Authored-By: Claude <noreply@anthropic.com>"

cases = []

def add(name, expect, payload, ascii=False):
    if isinstance(payload, bytes):
        data = payload
    elif isinstance(payload, str) and expect == "!2":
        data = payload.encode("utf-8")      # raw text, not JSON-encoded
    else:
        data = json.dumps(payload, ensure_ascii=ascii).encode("utf-8")
    cases.append((name, expect, data))

def call(tool, tool_input, cwd=True):
    p = {"session_id": "test", "transcript_path": work + "/t.jsonl",
         "hook_event_name": "PreToolUse", "permission_mode": "default",
         "tool_name": tool, "tool_input": tool_input}
    if cwd:
        p["cwd"] = work
    return p

def bash(cmd):
    return call("Bash", {"command": cmd, "description": "test"})

def write(content, path="notes.md"):
    return call("Write", {"file_path": work + "/" + path, "content": content})

def edit(old, new, **kw):
    d = {"file_path": work + "/notes.md", "old_string": old, "new_string": new}
    d.update(kw)
    return call("Edit", d)

def multiedit(edits):
    return call("MultiEdit", {"file_path": work + "/notes.md", "edits": edits})

def nbedit(src):
    return call("NotebookEdit", {"notebook_path": work + "/nb.ipynb",
                                 "cell_id": "c1", "new_source": src,
                                 "cell_type": "markdown", "edit_mode": "replace"})

# ---- Rule 1: em dash, violations ----
add("em dash: Write content", "2", write("Intro " + EM + " details\n"))
add("em dash: Write content, JSON \\u-escaped", "2", write("Intro " + EM + " details\n"), ascii=True)
add("em dash: Write content is only the character", "2", write(EM))
add("em dash: Write large content, at the end", "2", write("line - ok\n" * 20000 + "end " + EM + "\n"))
add("em dash: Write to a .py comment", "2", write("x = 1  # set x " + EM + " the count\n", "a.py"))
add("em dash: Write payload without cwd", "2", call("Write", {"file_path": work + "/n.md", "content": "a " + EM + " b"}, cwd=False))
add("em dash: Edit new_string", "2", edit("old text", "new " + EM + " text"))
add("em dash: Edit new_string with replace_all", "2", edit("a", "a " + EM, replace_all=True))
add("em dash: MultiEdit second edit new_string", "2", multiedit([
    {"old_string": "one", "new_string": "uno"},
    {"old_string": "two", "new_string": "dos " + EM + " deux"}]))
add("em dash: NotebookEdit new_source", "2", nbedit("# Title " + EM + " subtitle"))
add("em dash: Bash grep pattern (searching for the character stays possible)", "0", bash("grep -rn '" + EM + "' docs/"))

# ---- Rule 1: near misses, allowed ----
add("no em dash: Write with hyphen", "0", write("Intro - details\n"))
add("no em dash: Write with en dash", "0", write("Pages 10" + EN + "20\n"))
add("no em dash: Write with double hyphen", "0", write("Intro -- details\n"))
add("no em dash: Write with \\u2014 escape text", "0", write('EM = "\\u2014"\n', "a.py"))
add("no em dash: Write with &mdash; entity", "0", write("<p>a &mdash; b</p>\n", "a.html"))
add("no em dash: Edit removing an em dash (only old_string has it)", "0", edit("a " + EM + " b", "a - b"))
add("no em dash: MultiEdit only old_string has it", "0", multiedit([{"old_string": "x " + EM + " y", "new_string": "x - y"}]))
add("no em dash: NotebookEdit with hyphen", "0", nbedit("# Title - subtitle"))
add("no em dash: Bash echo with en dash", "0", bash('echo "1' + EN + '2"'))
add("no em dash: Bash with hyphens and --flags", "0", bash("ls -la --color=never -- ./docs"))

# ---- Rule 2: agent co-author or Generated line in commits / PRs, violations ----
add("commit: -m twice, Claude co-author", "2", bash('git commit -m "Fix parser" -m "' + CO + '"'))
add("commit: one -m with newline trailer, Claude Opus", "2",
    bash('git commit -m "Fix parser\n\nCo-Authored-By: Claude Opus 4.1 <noreply@anthropic.com>"'))
add("commit: --amend, Claude Sonnet, Co-authored-by casing", "2",
    bash('git commit --amend -m "Fix parser" -m "Co-authored-by: Claude Sonnet 4.5 <noreply@anthropic.com>"'))
add("commit: env-var prefix, Claude Haiku", "2",
    bash('GIT_AUTHOR_NAME=me git commit -m "Fix" -m "Co-Authored-By: Claude Haiku 4.5 <noreply@anthropic.com>"'))
add("commit: env command prefix, bare Opus", "2",
    bash('env GIT_EDITOR=true git commit -m "Fix" -m "Co-Authored-By: Opus <noreply@anthropic.com>"'))
add("commit: Claude Code as co-author", "2",
    bash('git commit -m "Fix" -m "Co-Authored-By: Claude Code <noreply@anthropic.com>"'))
add("commit: cd && add && commit, Generated line", "2",
    bash('cd /repo && git add -A && git commit -m "Fix parser" -m "' + GEN + '"'))
add("commit: git -C dir commit", "2", bash('git -C /repo commit -m "Fix" -m "' + CO + '"'))
add("commit: -am", "2", bash('git commit -am "Fix\n\n' + CO + '"'))
add("commit: --trailer", "2", bash('git commit -m "Fix" --trailer "Co-authored-by: Claude <noreply@anthropic.com>"'))
add("commit: heredoc via -F -", "2", bash("git commit -F - <<'EOF'\nFix parser\n\n" + CO + "\nEOF"))
add("commit: heredoc via $(cat), Generated md line and co-author", "2",
    bash("git commit -m \"$(cat <<'EOF'\nFix parser\n\n" + GEN_MD + "\n\n" + CO + "\nEOF\n)\""))
add("commit: Generated md link, claude.ai URL", "2", bash('git commit -m "Fix" -m "' + GEN_MD2 + '"'))
add("commit: Generated md line only", "2", bash('git commit -m "Fix" -m "' + GEN_MD + '"'))
add("pr create: --body with Generated md line", "2",
    bash('gh pr create --title "Fix parser" --body "## Summary\n- fix\n\n' + GEN_MD + '"'))
add("pr create: -b with Claude co-author", "2", bash('gh pr create -t "Fix" -b "Fix.\n\n' + CO + '"'))
add("pr create: heredoc body", "2",
    bash("gh pr create --title \"Fix\" --body \"$(cat <<'EOF'\n## Summary\n- fix\n\n" + GEN_MD + "\nEOF\n)\""))
add("pr create: cd && chain", "2", bash('cd /repo && git push -u origin b && gh pr create --title "Fix" --body "' + GEN + '"'))
add("pr edit: --body with Generated line", "2", bash('gh pr edit 42 --body "Updated.\n\n' + GEN + '"'))

# ---- Rule 2: near misses and clean, allowed ----
add("commit: clean message", "0", bash('git commit -m "Fix parser"'))
add("commit: --amend --no-edit", "0", bash("git commit --amend --no-edit"))
add("commit: human co-author", "0", bash('git commit -m "Fix" -m "Co-authored-by: Jane Doe <jane@example.com>"'))
add("commit: message mentions Claude Code, no trailer", "0", bash('git commit -m "Update Claude Code hook settings"'))
add("commit: heredoc clean", "0", bash("git commit -F - <<'EOF'\nFix parser\n\nHandle empty input.\nEOF"))
add("pr create: clean body", "0", bash('gh pr create --title "Fix parser" --body "## Summary\n- fix"'))
add("pr edit: clean body", "0", bash('gh pr edit 42 --body "Updated summary"'))
add("pr view: no phrase", "0", bash("gh pr view 42"))
add("grep: Generated phrase", "0", bash('grep -rn "' + GEN + '" .'))
add("grep: co-author phrase, case-insensitive", "0", bash('grep -ri "co-authored-by: claude" docs/'))
add("echo: co-author phrase", "0", bash('echo "' + CO + '"'))
add("git log --grep co-author phrase", "0", bash('git log --grep="Co-Authored-By: Claude"'))
add("Write: file quotes Generated phrase", "0",
    write('- Never add a "' + GEN + '" line to commits.\n', "CLAUDE.md"))
add("Write: file shows co-author trailer example", "0", write("Example trailer:\n\n    " + CO + "\n", "docs/git.md"))
add("Edit: new_string quotes Generated phrase", "0", edit("old rule", 'Never add a "' + GEN + '" line.'))
add("MultiEdit: new_string quotes co-author phrase", "0", multiedit([{"old_string": "x", "new_string": "Do not add " + CO}]))

# ---- Rule 2: wrapped or prefixed commit / PR commands, violations ----
M = ' -m "Fix parser" -m "' + CO + '"'
add("wrapped commit: timeout 60", "2", bash("timeout 60 git commit" + M))
add("wrapped commit: timeout with signal option", "2", bash("timeout -s KILL 60 git commit" + M))
add("wrapped commit: command builtin", "2", bash("command git commit" + M))
add("wrapped commit: env VAR=x, Generated line", "2", bash('env GIT_EDITOR=true git commit -m "Fix" -m "' + GEN + '"'))
add("wrapped commit: time", "2", bash("time git commit" + M))
add("wrapped commit: brace group", "2", bash("{ git commit" + M + "; }"))
add("wrapped commit: subshell", "2", bash("(git commit" + M + ")"))
add("wrapped commit: if/then/fi", "2", bash("if true; then git commit" + M + "; fi"))
add("wrapped commit: for loop", "2", bash("for i in 1; do git commit" + M + "; done"))
add("wrapped commit: cd x && commit", "2", bash("cd x && git commit" + M))
add("wrapped commit: after ; separator", "2", bash("git add -A; git commit" + M))
add("wrapped commit: git -C dir, Generated md line", "2", bash('git -C dir commit -m "Fix" -m "' + GEN_MD + '"'))
add("wrapped commit: git -c key=value", "2", bash("git -c user.name=me commit" + M))
add("wrapped commit: sudo", "2", bash("sudo git commit" + M))
add("wrapped commit: nohup", "2", bash("nohup git commit" + M))
add("known limit: code inside bash -c is not parsed", "0", bash("bash -c 'git commit" + M + "'"))
add("wrapped commit: timeout + heredoc -F -", "2",
    bash("timeout 60 git commit -F - <<'EOF'\nFix parser\n\n" + CO + "\nEOF"))
add("wrapped commit: brace group + $(cat heredoc)", "2",
    bash("{ git commit -m \"$(cat <<'EOF'\nFix parser\n\n" + GEN_MD + "\nEOF\n)\"; }"))
add("wrapped commit: if/then + unquoted heredoc", "2",
    bash("if true; then git commit -F - <<EOF\nFix parser\n\n" + CO + "\nEOF\nfi"))
add("commit: GitHub Copilot co-author", "2",
    bash('git commit -m "Fix" -m "Co-authored-by: Copilot <175728472+Copilot@users.noreply.github.com>"'))
add("commit: Cursor Agent co-author", "2",
    bash('git commit -m "Fix" -m "Co-authored-by: Cursor Agent <cursoragent@cursor.com>"'))
add("gh api: create PR, -f body with co-author", "2",
    bash('gh api repos/o/r/pulls -f title="Fix" -f head=b -f base=main -f body="Fix.\n\n' + CO + '"'))
add("gh api: create PR, -F body with Generated line", "2",
    bash('gh api repos/o/r/pulls -F title="Fix" -F head=b -F base=main -F body="' + GEN + '"'))
add("gh api: create PR, --raw-field body", "2",
    bash('gh api repos/o/r/pulls --raw-field title=Fix --raw-field head=b --raw-field base=main --raw-field body="' + GEN_MD + '"'))
add("gh api: edit PR, -X PATCH -f body", "2",
    bash('gh api -X PATCH repos/o/r/pulls/42 -f body="Updated.\n\n' + CO + '"'))
add("gh api: create PR, --input heredoc JSON body", "2",
    bash("gh api repos/o/r/pulls --input - <<'EOF'\n" +
         json.dumps({"title": "Fix", "head": "b", "base": "main", "body": "Fix.\n\n" + GEN}) + "\nEOF"))
add("wrapped pr create: timeout", "2", bash('timeout 60 gh pr create --title "Fix" --body "' + GEN + '"'))
add("wrapped pr edit: brace group", "2", bash('{ gh pr edit 42 --body "Updated.\n\n' + CO + '"; }'))

# ---- Rule 2: wrapped commands with clean text, and trailer text outside a commit, allowed ----
C = ' -m "Fix parser"'
add("wrapped clean: timeout 60", "0", bash("timeout 60 git commit" + C))
add("wrapped clean: command builtin", "0", bash("command git commit" + C))
add("wrapped clean: env VAR=x", "0", bash("env GIT_EDITOR=true git commit" + C))
add("wrapped clean: time", "0", bash("time git commit" + C))
add("wrapped clean: brace group", "0", bash("{ git commit" + C + "; }"))
add("wrapped clean: if/then/fi", "0", bash("if true; then git commit" + C + "; fi"))
add("wrapped clean: for loop", "0", bash("for i in 1; do git commit" + C + "; done"))
add("wrapped clean: cd x && commit", "0", bash("cd x && git commit" + C))
add("wrapped clean: git -C dir", "0", bash("git -C dir commit" + C))
add("wrapped clean: sudo", "0", bash("sudo git commit" + C))
add("wrapped clean: nohup", "0", bash("nohup git commit" + C))
add("wrapped clean: timeout + heredoc", "0", bash("timeout 60 git commit -F - <<'EOF'\nFix parser\n\nHandle empty input.\nEOF"))
add("wrapped clean: human co-author in brace group", "0",
    bash('{ git commit -m "Fix" -m "Co-authored-by: Jane Doe <jane@example.com>"; }'))
add("gh api clean: create PR, -f body", "0",
    bash('gh api repos/o/r/pulls -f title="Fix" -f head=b -f base=main -f body="## Summary\n- fix"'))
add("gh api: list PRs piped to grep for co-author", "0",
    bash('gh api repos/o/r/pulls | grep "' + CO + '"'))
add("echo: Generated phrase into a file", "0", bash('echo "' + GEN + '" > notes.txt'))
add("echo: text that quotes a git commit with co-author", "0", bash("echo 'git commit -m \"Fix\" -m \"" + CO + "\"'"))
add("printf: co-author phrase", "0", bash("printf '%s\\n' '" + CO + "'"))
add("cat heredoc: co-author phrase", "0", bash("cat <<'EOF'\n" + CO + "\nEOF"))
add("grep: co-author phrase in git log output", "0", bash('git log --format=%B -n 20 | grep -c "' + CO + '"'))
add("grep: Generated md phrase, fixed string", "0", bash("grep -rF '" + GEN_MD2 + "' docs/"))
add("cd x && grep: co-author phrase", "0", bash('cd x && grep -rn "' + CO + '" .'))

# ---- Rule 2: git or gh invoked by absolute path ----
add("abs path: /usr/bin/git commit -m with co-author", "2", bash("/usr/bin/git commit" + M))
add("abs path: /usr/bin/git -C dir commit", "2", bash("/usr/bin/git -C dir commit" + M))
add("abs path: /usr/bin/gh pr create --body with co-author", "2",
    bash('/usr/bin/gh pr create --title "Fix" --body "Fix.\n\n' + CO + '"'))
add("abs path: /usr/bin/gh api pulls -f body with co-author", "2",
    bash('/usr/bin/gh api repos/o/r/pulls -f title="Fix" -f head=b -f base=main -f body="Fix.\n\n' + CO + '"'))
add("abs path: timeout 60 /usr/bin/git commit", "2", bash("timeout 60 /usr/bin/git commit" + M))
add("abs path clean: /usr/bin/git commit -m clean", "0", bash('/usr/bin/git commit -m "clean"'))
add("abs path: /usr/bin/git log piped to grep for co-author", "0", bash('/usr/bin/git log | grep "' + CO + '"'))
add("abs path: echo of /usr/bin/git commit with co-author", "0", bash('echo "/usr/bin/git commit ' + CO + '"'))

# ---- Other tools: not covered by either rule ----
add("Read: path with em dash", "0", call("Read", {"file_path": work + "/a " + EM + " b.md"}))
add("Grep tool: em dash pattern", "0", call("Grep", {"pattern": EM, "path": work}))
add("TodoWrite: em dash in todo", "0", call("TodoWrite", {"todos": [{"content": "a " + EM + " b", "status": "pending", "activeForm": "a"}]}))
add("WebSearch: em dash in query", "0", call("WebSearch", {"query": "em dash " + EM + " usage"}))
add("WebFetch: prompt with Generated phrase", "0", call("WebFetch", {"url": "https://example.com", "prompt": GEN}))
add("unknown tool: command field with em dash", "0", call("FooTool", {"command": "echo " + EM}))
add("unknown tool: command field with commit co-author", "0", call("FooTool", {"command": 'git commit -m "x" -m "' + CO + '"'}))

# ---- Empty or odd payloads ----
add("odd: empty object", "0", {})
add("odd: tool_name only", "0", {"tool_name": "Bash"})
add("odd: Bash with empty tool_input", "0", call("Bash", {}))
add("odd: Bash with empty command", "0", bash(""))
add("odd: Write with empty content", "0", write(""))
add("odd: MultiEdit with empty edits", "0", multiedit([]))
add("odd: tool_input null", "!2", {"tool_name": "Bash", "tool_input": None, "cwd": work})
add("odd: Write content null", "!2", call("Write", {"file_path": work + "/n.md", "content": None}))
add("odd: Bash command is a number", "!2", call("Bash", {"command": 123}))
add("odd: MultiEdit edits null", "!2", call("MultiEdit", {"file_path": work + "/n.md", "edits": None}))
add("odd: MultiEdit edits has non-object", "!2", call("MultiEdit", {"file_path": work + "/n.md", "edits": ["x", 1]}))
add("odd: top-level array", "!2", [])
add("odd: top-level string", "!2", "x")
add("odd: top-level null", "!2", None)

# ---- Bad JSON: must not block ----
add("bad json: empty stdin", "!2", b"")
add("bad json: whitespace only", "!2", b"  \n\t\n")
add("bad json: not json", "!2", "{not json")
add("bad json: truncated, holds em dash", "!2", '{"tool_name": "Bash", "tool_input": {"command": "echo ' + EM)
add("bad json: truncated, holds co-author commit", "!2",
    '{"tool_name": "Bash", "tool_input": {"command": "git commit -m \\"x\\" -m \\"' + CO)
add("bad json: invalid UTF-8 bytes", "!2", b'\xff\xfe{"tool_name": "Bash"}')

with open(os.path.join(work, "cases"), "w", encoding="utf-8") as idx:
    for i, (name, expect, data) in enumerate(cases):
        f = os.path.join(work, "p%03d.json" % i)
        with open(f, "wb") as out:
            out.write(data)
        idx.write("%s\t%s\t%s\n" % (expect, f, name))
PYEOF

tab=$(printf '\t')
total=0
failed=0
while IFS="$tab" read -r expect file name; do
    total=$((total + 1))
    (cd "$work" && python3 "$hook" <"$file" >/dev/null 2>"$work/err")
    rc=$?
    case $expect in
        '!2') [ "$rc" -ne 2 ] ;;
        *) [ "$rc" -eq "$expect" ] ;;
    esac
    if [ $? -eq 0 ]; then
        echo "ok   $name"
    else
        failed=$((failed + 1))
        echo "FAIL $name (expected exit $expect, got $rc)"
        printf '     payload: '
        dd if="$file" bs=400 count=1 2>/dev/null
        echo
        if [ -s "$work/err" ]; then
            printf '     stderr: '
            dd if="$work/err" bs=300 count=1 2>/dev/null
            echo
        fi
    fi
done <"$work/cases"

echo "$((total - failed))/$total passed"
[ "$failed" -eq 0 ]
