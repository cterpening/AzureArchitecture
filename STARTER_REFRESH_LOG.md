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
