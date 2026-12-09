# Runbook / how-to page: template

For a reader who wants to do one thing or fix one failure, often tired or in a hurry. Action only: no teaching and no
explanation of how the system works (link a reference page). Keep a sentence only if the reader would act differently without it.
Target: under 40 lines for a task, under 50 for a failure. Over that, split the page or move the explanation to a reference page.

## Layout (drop any part with nothing real to say)

1. **Title** in the reader's words ("Update the plugin", "Engineers cannot reach the server").
2. **Use this when ...** one line: the task, or the symptom that sends the reader here.
3. **Before you start**: only what must be true (access, a tool, a value to have ready), each with how to check it if not obvious.
4. **Steps**: numbered, one action each. The action in bold, the exact command or click in a code block, and "Expected:" with what the reader sees.
   A warning line immediately before a destructive or irreversible step, with its undo. Real names in commands (host, job, folder);
   capital placeholders only for values the reader supplies. Never a secret on a command line or in the page.
5. **Done when**: one check with its expected output, not "it should work".
6. **If it fails** (only for failures you have seen): a table Symptom | Fix, using the exact error text.

A failure page puts the quick checks first (check, what a bad result looks like, next step) and restores service before
finding the cause: restart, roll back or fail over come before diagnosis. Its symptom table stays short and each row links the one page that fixes that cause: a failure page never grows into a troubleshooting guide.

## Style

- A reader can do the task using only the bold actions, code blocks and "Expected" lines.
- No background, history or design. State a value that may drift (host, version, limit) once, or link its source.
- Mark a step not run on the real system once, at the top of the page, not on every line. Never invent an error string.
- Leave out commands with no source, secrets, and advice for cases nobody has seen.
- A page is only as good as its last cold read: someone with no context follows it against the real system and the page is fixed where they hesitate.
