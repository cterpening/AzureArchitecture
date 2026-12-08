# Starter refresh work log

Append one dated entry to this file for each batch, including a blocked or
no-change pass. Keep it short; put durable starter behavior in its README and
unresolved work in the [backlog](BACKLOG.md). Don't record credentials,
subscription identifiers, or other nonpublic environment details.

### Entry format

- **Date / starter / status:** reviewed, refreshed, or blocked.
- **Scope and changes:** exact starter or catalog entry, and files or behavior changed.
- **Evidence:** Terraform and Bicep commands and outcomes separately; tool versions or CI link when run. If not run, say so. Separate locally passed, CI passed, and sandbox deployment.
- **Commit or workflow:** cite the exact result, or say the log is included in the same commit.
- **Remaining gap / next action:** name what still needs doing. Record whether anything was published or deployed.

## 2026-12-08 | Hub-spoke catalog and site reconciliation | Reviewed

- Recorded prior offline verification separately for Terraform and Bicep in the Hub-spoke catalog entry; reviewed the public mapping and recorded gaps for six refreshed starters in [catalog/site-coverage.md](catalog/site-coverage.md).
- The checked-in catalog reader parsed 259 entries after the update. Terraform and Bicep suites were **not rerun** in this catalog-only batch. The entry cites the earlier Terraform mock plans and Bicep compile/structural checks in [1715caca](https://github.com/cterpening/AzureArchitecture/commit/1715cacadfacfd78b9d29451adf89d8ac6e358d4).
- Catalog and coverage notes: [4c3393a](https://github.com/cterpening/AzureArchitecture/commit/4c3393a99818bc46d84945838ffdd5a8641f3a48). No Azure deployment or public site change.
- Next: confirm the catalog evidence against both checked-in suites and report any mismatch before expanding public coverage.

## 2026-12-08 | App Service Landing Zone | Refreshed

- `web-app-service-landing-zone` covers one Linux app on a delegated subnet. In `web/app-service-landing-zone/`, updated the Terraform provider, Key Vault and diagnostics arguments, Bicep site runtime, regression suites, examples, README and architecture notes. Both entry points now select Node.js 24 LTS. Terraform retains its monitoring opt-out, Key Vault grant and identity state move. Updated the private catalog and site-coverage note.
- Locally ran `terraform init -upgrade -backend=false -input=false`, `terraform validate` and `terraform test` with Terraform 1.13.5, AzureRM 4.58.0 and random 3.9.1. Validation and both mock plans passed. Substituting Node.js 22 in a scratch copy failed the runtime assertion. Terraform 1.3.0 also passed init and validate. Terraform 1.11.0 passed both updated mock plans.
- Locally ran `python bicep/tests/validate.py --bicep <executable>` with Python 3.13.14 and Bicep CLI 0.49.2. Template and sample compilation, runtime, default and alternate SKU, identity, subnet and monitoring assertions passed. The old Node.js 18 template failed the new runtime assertion.
- The implementation, tests and this entry ship in the same commit. These are local results. No Azure deployment or public release occurred. Target-region availability, application startup and live state migration remain unverified.
