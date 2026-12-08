# Testing

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Lint errors, test failures and flaky tests are blockers: do not ship with any. Why: shipping known red erodes trust in every later signal.
- Never edit sample, example or reference data (real inputs a system learns from) to make it comply with a new rule; teach the rule through instructions and measure how it treats the unmodified data. Why: edited samples stop being representative and hide the rule's real false-positive and false-negative rates.
- Watch the checks of what you push or merge until they finish, including the main branch after a merge, and watch long jobs for stalls. On the first failure, read its log, stop the rest of that run, fix it, then re-run only the failed or affected checks; let one full run confirm the rest (the remote one, if it runs on push) instead of repeating it locally. Why: the user should never be the one to spot a red check, and waiting on or repeating runs that cannot change the outcome only adds delay.
- Before calling work done, run it end to end the way its user will meet it: realistic input, a clean setup rather than your own local config, and the real output shown. Keep anything the run creates in one throwaway place and remove it afterwards; if a real run is impossible, say exactly what is untested. Why: reading the code or a review misses what only a run shows, and test leftovers become someone else's cleanup.
- Test a rule, classifier, prompt or skill on inputs that were not used while building it: inputs written before reading the rules, or real data held out; do not test only on the examples it was tuned on. Why: examples picked after seeing the rules fit them and hide the real error rate.
