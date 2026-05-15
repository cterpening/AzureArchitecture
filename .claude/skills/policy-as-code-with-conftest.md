# Policy As Code With Conftest

- Use Conftest when you need policy checks that can run locally and in CI against Terraform plans or configuration.
- Keep policy rules focused on enforceable controls such as tagging, approved SKUs, network exposure, or restricted regions.
- Prefer plan-based policy checks when configuration-only checks would miss computed values.
- Treat policy failures as review signals first; fix the root governance issue rather than suppressing the rule by default.
