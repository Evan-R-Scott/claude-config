---
name: rules-testing
description: "Rules for fixing a bug, running tests, handling a lint or test failure, and telling the user work is done. Use before any of those steps."
---

# Testing

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Lint errors, test failures and flaky tests are blockers: do not ship with any. Why: shipping known red erodes trust in every later signal.
- Never edit sample, example or reference data (real inputs a system learns from) to make it comply with a new rule; teach the rule through instructions and measure how it treats the unmodified data. Why: edited samples stop being representative and hide the rule's real false-positive and false-negative rates.
- Watch the checks of what you push or merge until they finish, including the main branch after a merge, and watch long jobs for stalls. On the first failure, read its log, stop the rest of that run, fix it, then re-run only the failed or affected checks; let one full run confirm the rest (the remote one, if it runs on push) instead of repeating it locally. Why: the user should never be the one to spot a red check, and waiting on or repeating runs that cannot change the outcome only adds delay.
- Test a rule, classifier, prompt or skill on inputs that were not used while building it: inputs written before reading the rules, or real data held out; do not test only on the examples it was tuned on. Why: examples picked after seeing the rules fit them and hide the real error rate.
- Before calling any part blocked or untestable, try every way you can reach (credentials, tools and logins the environment already has, a local or equivalent resource, captured real data, a re-check of a service you think is down); list as untested only what still fails, with what you tried. Why: an assumed blocker skips checks the session could run and makes the user point out what was there.
- Test on a copy you have confirmed contains the change (deployed, pulled, rebuilt, reloaded), checked by a version, timestamp or behavior only the new code has. Why: a test of a stale copy passes or fails for reasons unrelated to the change and wastes whole runs.
- For a bug fix, first reproduce the bug end to end, as an end user would hit it. Why: a fix you cannot see fail first cannot be shown to work.
