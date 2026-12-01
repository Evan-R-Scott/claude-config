# Workflow

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Plan before starting any work, and get the plan approved before implementing. Why: cheap to change a plan, costly to undo built work.
- Delegate wide codebase exploration and log analysis to subagents. Why: keeps the main session context clean.
- For technical decisions, weigh development cost little. Prefer quality, simplicity, robustness, scalability and maintainability. Why: the cost of doing it right is small next to the cost of owning a poor design.
- Before merging a docs change, review it against the docs standards. After merging, delete the branch. Why: stale branches and unreviewed docs accumulate.
- Split work into small, incremental pull requests, each self-contained and reviewable on its own, instead of one large change. Why: large PRs are slow and hard to review, hide defects and conflict with other work, while small ones are reviewed faster and merged or rolled back safely.
- In a review-fix loop, write a fixed scope anchor (purpose, target, in/out of scope) before round 1 and give it to every reviewer round; fix only in-scope findings and defer the rest to the final message. Why: later rounds drift into unrelated issues and the loop never converges.
- In every review and plan, check that each rule, default, check and test derives from a contract or stated principle, not from the few examples at hand; keep product-specific values out of logic, send unrecognized input to the safe outcome, and make a finding's fix address the whole class of the issue. Why: rules fitted to a handful of samples pass those samples and misclassify the next valid case, and one-instance patches leave the class open.
- Run jobs that do not depend on each other in parallel instead of one after another (for example tests, checks, reviews, builds, other tasks), and use unbuffered output so progress is visible. Why: sequential runs add up the waits, while independent jobs finish in about the time of the slowest.
- When a new task starts (decide what counts as one), tell the user it is a good moment to run /compact, since the agent cannot run it itself. Why: carrying a finished task's context into the next wastes tokens.
- Delegate a task to a cheaper model when it is manual and simple, and to a stronger model when it needs complex reasoning or critical thinking; delegate only when the benefit is clear, not for every task. Use the most expensive tier sparingly (a design decision, a risky rewrite, an independent audit), never for routine edits, checks or review rounds. Why: matching model cost to task difficulty saves tokens, and the top tier costs several times more per token without improving routine work.
