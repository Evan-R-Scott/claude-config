# Tooling

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Never print the contents of shell rc or config files that may hold credentials; list variable names only. Why: tokens and passwords shown in output land in the conversation and have to be rotated.
