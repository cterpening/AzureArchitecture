# /upgrade-providers

Plan a Terraform provider upgrade with minimal deployment surprise.

## Prompt template

Inspect the Terraform repo and prepare the safest provider-upgrade workflow.

- Identify current provider constraints and lockfile state.
- Recommend the smallest sensible upgrade step.
- Call out resources likely to drift or force replacement.
- Recommend validation steps, including fmt, validate, and a fresh plan.

## Suggested permission mode

`--permission-mode plan`.
