# /whatif

Run an Azure deployment preview before applying infrastructure changes.

## Prompt template

Inspect the current Azure infrastructure change and prepare the safest `what-if` command for its scope.

Requirements:

- Determine whether the deployment should run at resource-group, subscription, or management-group scope.
- Prefer Bicep inputs when available.
- List the exact `az deployment * what-if` command to run.
- Summarize the expected blast radius and any prerequisites.

## Suggested permission mode

`--permission-mode plan` until the scope and parameters are confirmed.
