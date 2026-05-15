# /bicep-whatif

Prepare the right Azure `what-if` flow for the current Bicep change.

## Prompt template

Review the Bicep change and determine the correct `what-if` command and scope.

- Identify whether the deployment is resource-group, subscription, or management-group scoped.
- Prefer read-only preview before any deployment.
- Summarize likely blast radius and prerequisites.

## Suggested permission mode

`--permission-mode plan`.
