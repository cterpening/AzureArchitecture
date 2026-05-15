# /plan

Compatibility alias for `/terraform-plan`. Prefer the namespaced command in new multi-stack repos.

---

# /terraform-plan

Prepare and review a Terraform plan for the current infrastructure change.

## Prompt template

Inspect the Terraform change and do the following:

- Run or propose the narrowest useful `terraform plan` command.
- Summarize blast radius, replacements, destroys, and manual prerequisites.
- If the repo is multi-environment, identify the workspace, var file, or backend context that matters.
- Prefer a review workflow that stops before apply.

## Suggested permission mode

`--permission-mode plan`.
