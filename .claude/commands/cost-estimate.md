# /cost-estimate

Prepare a lightweight Azure cost-estimate workflow for the current change.

## Prompt template

Review the Azure change and produce the narrowest useful cost-estimate approach.

Requirements:

- Prefer read-only CLI or pricing steps first.
- Call out where pricing is only directional because SKU, scale, or reservation context is missing.
- Include tags or workload dimensions that should be preserved for cost reporting.
- Prefer CAF-style workload and environment context in the summary.

## Suggested permission mode

`--permission-mode plan`.
