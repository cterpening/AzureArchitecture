# /import

Compatibility alias for `/terraform-import`. Prefer the namespaced command in new multi-stack repos.

---

# /terraform-import

Prepare a safe Terraform import workflow for existing infrastructure.

## Prompt template

Review the current Terraform code and determine how to import `$ARGUMENTS` safely.

- Identify the target resource address.
- Identify the import ID shape.
- Call out any state or module context needed before import.
- Recommend a follow-up plan to verify the imported state matches code intent.

## Suggested permission mode

`--permission-mode plan`.
