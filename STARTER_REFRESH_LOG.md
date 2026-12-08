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
- Landed on private `main` in [be33679](https://github.com/cterpening/AzureArchitecture/commit/be33679e3f20947aaacb0317b383a3c67591f6f8). No GitHub Actions workflow triggered for this commit. A follow-up local `terraform test -var-file=terraform.tfvars.example` also passed both cases.

## 2026-12-08 | Multi-Region Web App | Refreshed

- `web-multi-region-web-app` uses Traffic Manager priority routing and independent regional databases. Updated the Terraform root, app, vault, diagnostics, runtime variable and sample in `web/multi-region-web-app/`, the supported `bicep/main.bicep` and its JSON sample, both test suites, architecture notes and READMEs. The private catalog links to the current Microsoft multi-region App Service guidance and describes the DNS routing variant. Updated the private coverage note and closed the two-starter runtime backlog.
- The two Linux apps and their optional staging slots default to .NET 10. Terraform pins AzureRM 4.58.0, keeps the access-policy model and sets the provider-required 10-minute eviction threshold only when an App Service health path is configured. Existing state was not migrated. The historical split Bicep fragments and Static Web Apps starter were outside the batch.
- Locally ran `terraform init -upgrade -backend=false -input=false`, `terraform validate` and `terraform test` with Terraform 1.13.5, AzureRM 4.58.0 and random 3.9.1. All five mock plans passed, covering the default, runtime override, both feature opt-outs and a null health path. They also passed with the shipped tfvars example and on Terraform 1.7.0. Terraform 1.5.0 passed backend-disabled initialization and validation. Negative controls caught a hard-coded runtime on either resource type and an unconditional eviction threshold with a null path.
- Locally ran `python bicep/tests/validate.py --bicep <executable>` with Python 3.13.14 and Bicep CLI 0.49.2. The compiled regional loops, app and slot runtime expressions, sample runtime, routing, staging condition and parent dependency passed. Negative controls caught the old default/sample, hard-coded runtime expressions and a missing slot dependency.
- The tests and this entry ship in the same commit. No Azure deployment or public release occurred. Runtime availability in both target regions, live upgrade behavior and application/data failover remain unverified. See the backlog for the existing Terraform Key Vault policy conflict.
