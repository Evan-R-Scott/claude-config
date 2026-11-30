# Testing

Cap: 80 lines. Short rules, each with its reason. Rewritten in place by /curate; no dates or changelog.

- Lint errors, test failures and flaky tests are blockers: do not ship with any. Why: shipping known red erodes trust in every later signal.
- Never edit sample, example or reference data (real inputs a system learns from) to make it comply with a new rule; teach the rule through instructions and measure how it treats the unmodified data. Why: edited samples stop being representative and hide the rule's real false-positive and false-negative rates.
