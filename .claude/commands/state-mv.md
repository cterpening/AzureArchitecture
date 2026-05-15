# /state-mv

Prepare a safe Terraform state move for a refactor.

## Prompt template

Review the Terraform refactor and determine whether a `terraform state mv` step is required.

- Identify the current address and destination address.
- Explain why the move is needed.
- Recommend backup and verification steps before touching state.
- Prefer a review path that minimizes accidental replacements.

## Suggested permission mode

`--permission-mode plan`.
