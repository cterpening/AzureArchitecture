# /helm-diff-plan

Prepare a Helm diff and release review plan for the current change.

## Prompt template

Inspect the changed chart or values and:

- Identify the smallest useful `helm template` or `helm diff` scope.
- Summarize rollout, config, and secret-handling risk.
- Keep recommendations environment-aware.

## Suggested permission mode

`--permission-mode plan`.
