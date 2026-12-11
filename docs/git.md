# Git and pull requests

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Merge a pull request with rebase, never squash: `gh pr merge <n> --rebase --delete-branch`. Why: each commit lands on the main branch as written, so history keeps the steps and who did what.
- Because commits land as written, write every commit message as the final one, with no attribution lines, and clean the branch history (fixups, reverts of your own work) before merging. Why: a rebase merge cannot hide a messy or wrong commit the way a squash message can.
- Merge only after the user's explicit yes and with the required checks green; when the only change since a green run cannot affect the checks (for example docs only, or the one failed check now passes alone), say so and offer to merge without a full re-run, since bypassing a required check still needs the user's yes. Why: a merge is outward-facing and hard to undo.
- Before pushing a branch or opening a pull request, run review loops on the local changes (review, fix, re-review) until you are satisfied with them, so others only see reviewed work. Why: teammates reviewing unreviewed work wastes their time, and a finding that arrives after the checks passed forces a slow re-run.
- Commit in small logical blocks, often: one logical change per commit, never squash or amend a branch into one large commit. Why: small commits are traceable and reviewable, and a rebase merge keeps them as written.
- For any push, PR or other write to this config repo (`claude-config`, remote `Evan-R-Scott/claude-config`), run `gh auth switch --user Evan-R-Scott` first and restore the previous account (`gh auth status` shows it) when done, without asking; other repos keep the default account. Why: the default account has no write access here and a push fails with a 403.
