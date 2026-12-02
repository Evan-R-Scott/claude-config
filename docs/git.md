# Git and pull requests

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Merge a pull request with rebase, never squash: `gh pr merge <n> --rebase --delete-branch`. Why: each commit lands on the main branch as written, so history keeps the steps and who did what.
- Because commits land as written, write every commit message as the final one, with no attribution lines, and clean the branch history (fixups, reverts of your own work) before merging. Why: a rebase merge cannot hide a messy or wrong commit the way a squash message can.
- Merge only after the user's explicit yes and with the required checks green. Why: a merge is outward-facing and hard to undo.
