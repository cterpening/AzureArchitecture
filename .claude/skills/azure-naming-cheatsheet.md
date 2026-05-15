# Azure Naming Cheatsheet

Use naming patterns that are consistent, short, and environment-aware.

## Default pattern

- `<workload>-<env>-<region>-<instance>` is the baseline pattern unless the organization already uses a stricter convention.
- Keep workload tokens short and stable across services.
- Prefer environment tokens such as `dev`, `test`, `prod`.
- Prefer region abbreviations that your team already recognizes.

## CAF-oriented reminders

- Make names predictable enough to scale across subscriptions and landing zones.
- Pair naming with mandatory tags such as application, environment, owner, cost center, and data classification.
- Do not rely on names alone for governance; combine them with tags and policy.
