# Bicep Best Practices

- Prefer Bicep modules over large monolithic templates once a deployment has clear reusable boundaries.
- Keep parameters explicit and typed; avoid free-form `object` parameters unless the resource really requires them.
- Use outputs for values that downstream deployments or operators actually need.
- Avoid embedding secrets in templates; prefer Key Vault references and managed identity-based access.
- Use deterministic names and tags so templates align with CAF-oriented governance expectations.
- Validate with `bicep build` and `az deployment * what-if` before deployment.
