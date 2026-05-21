# /validate-pattern

Validate a single AzureSandbox pattern (or all patterns) before marking it implemented.

## Prompt template

Determine which pattern directory to validate — use the pattern the user names, or the current working pattern if none is given. Then:

1. **Run validation** using the appropriate script for the platform:
   - Windows (PowerShell): `.\scripts\validate-pattern.ps1 <pattern-dir>`
   - Linux/macOS (Bash): `./scripts/validate-pattern.sh <pattern-dir>`
   - To auto-fix formatting: add `-FixFmt` (PS1) or `--fix-fmt` (sh)

2. **Review each check** in the output:
   - `terraform fmt -check` — if it fails, re-run with `-FixFmt`/`--fix-fmt` to apply fixes
   - `terraform init -backend=false` — if it fails, inspect provider requirements in `versions.tf`
   - `terraform validate` — if it fails, fix the reported `.tf` errors and re-run
   - `az bicep build bicep/main.bicep` — if it fails, fix the reported `.bicep` errors and re-run
   - Bicep module builds (if `bicep/modules/` exists) — fix any reported errors and re-run

3. **Re-run** `validate-pattern.ps1` / `validate-pattern.sh` after each fix until all checks show `[PASS]`.

4. **Confirm cleanup** — ensure the script's cleanup step removed `.terraform/`, `.terraform.lock.hcl`, `terraform.tfstate*`, and any compiled `bicep/main.json` artifacts. Run `git status` to verify no unwanted files are staged or untracked.

5. **Report** the final `Result: PASS` or `Result: FAIL` and what (if anything) was fixed.

To validate **all** patterns at once:
- PowerShell: `.\scripts\validate-all.ps1 [-FixFmt]`
- Bash: `./scripts/validate-all.sh [--fix-fmt]`

## When to use

Run `/validate-pattern` before marking any pattern as `implemented` in `IMPLEMENTATION_LOG.md` or closing a related GitHub issue.

## Suggested permission mode

`--permission-mode auto` when the repo already has Terraform and Azure CLI toolchains installed.
