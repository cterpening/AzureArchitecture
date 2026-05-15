# /fmt-and-validate

Format and validate Terraform changes before planning.

## Prompt template

Inspect the changed Terraform files and:

- Run `terraform fmt` for the touched scope.
- Run `terraform validate` when initialization requirements are satisfied.
- Call out any missing `terraform init` or provider/plugin prerequisites.
- Keep fixes narrow and rerun the same checks after each change.

## Suggested permission mode

`--permission-mode auto` when the repo already has a working Terraform toolchain.
