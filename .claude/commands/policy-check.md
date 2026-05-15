# /policy-check

Check whether an Azure change is likely to collide with policy or governance controls.

## Prompt template

Review the Azure change and identify governance checks to run before deployment.

Requirements:

- Prefer read-only checks first.
- Call out naming, tagging, location, SKU, networking, or RBAC choices that commonly violate policy.
- Suggest the narrowest `az policy` or deployment validation command that can reduce deployment surprises.
- If the repo already encodes org policy assumptions, align to those before inventing new guidance.

## Suggested permission mode

`--permission-mode plan`.
