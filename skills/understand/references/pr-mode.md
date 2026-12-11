# Reading a pull request

Read in full when the target names a pull or merge request. It replaces reading a target in Step 2 of `SKILL.md` and sets the shape of the explanation in Step 3. Never check out a branch in the user's clone: it can fail on a dirty tree and it moves their work. For `--brief` do only the fetch and a diff read (or its fallback), keep to the `--brief` length, and skip the clone and head-file reads. The commands use GitHub's `gh`; on another host use that host's CLI or read the page.

### Step 1: Fetch PR metadata and diff

`<pr>` below is the URL as given, or for `owner/repo#N` the arguments `N --repo owner/repo`, or for a bare number `N` (inside the clone).

```bash
gh pr view <pr> --json number,title,url,body,headRefOid,changedFiles --jq '{number,title,url,body:.body[:6000],headRefOid,changedFiles}'
gh pr diff <pr>
```

Take `<host>`, `<owner>` and `<repo>` from the `url` field. If `gh` fails on auth or access, show the raw error and stop. If only `gh pr diff` fails because the diff is too large, use the per-file patches instead: `gh api --hostname <host> --paginate repos/<owner>/<repo>/pulls/<number>/files`.

### Step 2: Find the files at the PR head

If the current directory, or a sibling directory named after the repo, is a clone whose `git remote -v` points at `<host>/<owner>/<repo>` (any URL form) and whose `git rev-parse HEAD` equals `headRefOid`, read files from its working tree. Otherwise read at the PR head the files you explain in depth (the diff is enough for the rest) with `gh api --hostname <host> "repos/<owner>/<repo>/contents/<path>?ref=<headRefOid>" -H "Accept: application/vnd.github.raw"`, and CLAUDE.md or AGENTS.md the same way. A fork PR's head is readable through the base repo's API; if that fails, say the head cannot be read and explain from the diff alone.

### Step 3: Explain the PR

Weigh changes by substance: explain source and prose changes in depth, tests briefly (what behavior they pin), and generated, lock and trivial changes in one line each. For a PR with many files, explain the ones that carry the change, summarize the rest by area and offer to go deeper; `--deep` covers them all.

Explain it as one thing: its purpose (from the description, marked as the author's statement, and say where the code does something the description does not), the main changes by area with key hunks quoted sparingly, and why only per the "why only from sources" rule. If the user asks about CI, review threads or comments, use the `pr-info` skill with `--no-checkout`.
