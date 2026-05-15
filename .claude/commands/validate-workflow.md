# /validate-workflow

Review or validate the current workflow change before merge.

## Prompt template

Inspect the changed workflow files and:

- Check permissions, triggers, matrix behavior, and cache use.
- Identify the narrowest validation step available in the repo.
- Summarize any risky secrets or publish behavior.

## Suggested permission mode

`--permission-mode plan`.
