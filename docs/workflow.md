# Workflow

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

## Design decisions

- Meet correctness and completeness first, then cut whatever the goal does not need (code, options, text, tests that guard nothing). Why: unneeded parts add review cost, bugs and upkeep, while a dropped needed part breaks correctness.
- Prefer quality, robustness and maintainability over development cost, and scalability only where growth is real. Why: doing it right costs little next to owning a poor design.
- Add complexity for a rare case only after measuring how often real data hits it and what the simple version loses; if the loss is small, keep the simple version and document the known limit. Why: fixes for imagined cases never converge, since each review finds the next one.
- Derive each rule, default, check and test from a contract or stated principle, not from the examples at hand. Why: rules fitted to samples pass those samples and misclassify the next valid case.
- Keep product-, machine- and user-specific values out of logic and config. Why: they make the rule wrong everywhere else.
- Read data from the source that maintains it, not from a copy or hand-kept list. Why: copies drift silently.
- Send unrecognized input to the safe outcome. Why: an unknown must fail safe, not pass.
- Make a finding's fix address the whole class of the issue, not one instance. Why: a one-instance patch leaves the class open.
- Build each capability as an independent unit with a clear contract (needs, does, returns, how it fails), not one fixed flow. Why: a fixed flow fails every request outside it, while units with contracts can be reused and combined.
- When changing or replacing something others use, list what it does today, keep each item, put new behavior behind an opt-in, and name each consumer and why it is unaffected. Why: a change made for one new caller silently breaks the others.

## Planning and review

- For a non-trivial change, offer the plan skill before implementing, have a fresh agent review the plan, and get approval first. Why: a plan is cheap to change while built work is costly to undo.
- Every review and plan review first asks the Design decisions questions above, simplicity before anything else. Why: reviews are where an unneeded part or a missing needed one is cheapest to catch.
- Run every review on the strongest model tier and hand implementation of a settled plan to the cheapest tier that can follow it. Why: a missed flaw costs most in review, and a different tier has different blind spots.
- In a review-fix loop, write a scope anchor (purpose, target, in/out of scope) before round 1, give it to every round, fix only in-scope findings and defer the rest to the final message. Why: later rounds drift into unrelated issues and never converge.
- Split work into small pull requests, each self-contained and reviewable alone. Why: large PRs are slow to review, hide defects and conflict with other work.
- Before merging a docs change, review it against the docs standards; after merging, delete the branch. Why: unreviewed docs and stale branches accumulate.

## Delegation

- Delegate wide codebase sweeps and log analysis to subagents; do not delegate a lookup you can run in a few calls. Why: it keeps the main context clean without paying for needless handoffs.
- Match the model to the difficulty: give routine search or check agents a cheaper model when their definition sets none, and leave a definition's own model alone. Why: an unset model inherits the main one.
- Hand work to subagents as files under `~/claude-work/<project>/<task>/`, pass absolute paths and take back a path plus a few lines. Layout: `~/.claude/docs/work-files.md`. Why: files survive /compact and cost fewer tokens than regenerated text.
- Give each subagent only the context its role needs: an implementer gets the task and exact files, a reviewer or critic gets the goal and target path, a researcher gets the question. Why: surplus context, such as the author's reasoning or your hypothesis, makes the agent agree instead of check.
- Run independent jobs in parallel with unbuffered output, and stop each agent or job once its result is in or superseded. Why: independent jobs finish in about the time of the slowest.
- Use git worktrees when they help parallel work, and name every branch and worktree folder after its task (a short slug), never with words like claude, agent or worktree. Why: teammates read branch names and PR titles as ordinary task names.

## Working with the user

- Before asking, check what you can reach yourself (code, logs, docs, the tools and logins you have), and decide what the goal, code or a stated principle settles. Why: questions you could answer stall the work.
- Ask only about preferences, access you lack, and outward-facing or irreversible steps. Give your recommendation with every question and a worth-doing verdict on every option, finding or nit you list. Why: it pushes the decision back to the user in its cheapest form.
- Treat an approval given for a kind of action as covering the rest of the task unless a rule requires confirmation each time; record it with its limits in the task's state file. Why: asking again stalls the work, and an unrecorded approval is lost at /compact.
- Before each new revision of a file the user may also edit, re-read its current state and keep their edits and earlier agreed points; never regenerate from your own earlier copy. Why: a stale copy silently discards their work.
- For anything long-running or acting for a user, report progress as it happens with the real links, paths and ids, and check that output yourself. Why: a quiet or placeholder-filled run looks like a hang and its results cannot be reached.

## Finishing

- When you finish, say in one line what is reviewed, tested, committed, pushed and merged. Why: a report on only the last step hides open work.
- List only the steps the user must take, in order, as complete copy-paste commands with real values (look them up, no placeholders), and do every follow-through step you can reach yourself. Why: a placeholder run as written fails, and leftover follow-through costs a round trip.
- Re-read the plan or handoff and the remote state (branches, PRs; other sessions may have moved them), then name each open item with your recommended next step. Why: other sessions change state, so memory of it misreports what is open.
- When a task finishes, tell the user it is a good moment for /clear before an unrelated task, or /compact if the next needs the context. Why: every request re-reads the whole context, so a finished task's context adds to later costs.
