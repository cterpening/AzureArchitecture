# CAF Assessment — Data Lake with Azure Data Lake Storage

**Last assessed:** 2026-09-30
**Pattern:** `data/data-lake-with-azure-data-lake-storage/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/data-guide/scenarios/data-lake

> **Assessment refresh note:** The previous assessment (Rev A, 2026-05-08) was written against Bicep files that include Cosmos DB and a full networking layer not present in the Terraform. This assessment is grounded in the actual Terraform IaC (`storage.tf`, `key-vault.tf`, `monitoring.tf`, `rbac.tf`, `locals.tf`).

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ⚠️ Partial 5/6 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 4/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~66% — functional reference pattern with known hardening gaps
**Production score (hardening applied):** ~83% — acceptable after fixes noted below

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_key_vault` | `true` | Deploys Key Vault for secret storage; Key Vault diagnostics conditional on this flag | Separable from storage-only deployments |
| `assign_current_user_storage_blob_data_owner` | `false` | Grants deploying principal Storage Blob Data Owner on the account | Dangerous as a standing default — grant post-deploy |
| `storage_replication_type` | `"LRS"` | Change to `"GRS"` or `"GZRS"` for geo-redundancy | Cost — GRS is 2× LRS |

---

## Reliability

### ✅ Compliant
- ADLS Gen2 (`is_hns_enabled = true`) — purpose-built for big-data analytics workloads
- Blob and container soft delete retain deleted data for the configured recovery window. The hierarchical namespace supports directory recovery.
- Soft delete on blobs (7 days) and containers (7 days) — protects against accidental deletion
- Log Analytics workspace deployed unconditionally — central observability always present

### ❌ Gaps
- `storage_replication_type` defaults to `"LRS"` — single-datacenter storage; no geo-redundancy out of the box. **Change to `"GRS"` or `"GZRS"` for production.**
- Soft-delete retention is 7 days — marginal for production; recommend ≥ 30 days for blob and container delete retention.
- No Azure Monitor alert rules deployed — storage capacity, failed auth, and throttling events are not alerted on.

---

## Security

### ✅ Compliant
- `min_tls_version = "TLS1_2"` — transit encryption enforced
- `allow_nested_items_to_be_public = false` — no anonymous blob access
- All 6 mandatory CAF tags present in `locals.tf` (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`)
- `DataClassification = "Confidential"` hardcoded — correct for a data lake
- Key Vault with soft delete (7 days) when `enable_key_vault = true`
- Key Vault audit logs (`AuditEvent`) sent to Log Analytics when Key Vault is enabled

### ❌ Gaps
- `shared_access_key_enabled = true` — shared-key access left on; **set to `false` and enforce RBAC-only access** (requires managed identity or Azure AD auth for all data-plane callers).
- No managed identity on the storage account itself — there is no system-assigned or user-assigned identity resource, so workloads that write to the lake cannot authenticate via managed identity without a separate identity being provided. **Add `identity { type = "SystemAssigned" }` to `azurerm_storage_account.main`.**
- Key Vault `purge_protection_enabled = false` — soft-deleted vaults can be immediately purged. **Set to `true` for production.**
- Key Vault `soft_delete_retention_days = 7` — minimum; increase to 90 days for production.

---

## Cost Optimization

### ✅ Compliant
- Storage account tier is `Standard` with configurable access tier (`Hot`/`Cool`) — appropriate default
- `storage_replication_type` is parameterised — caller can right-size replication (LRS for dev, GRS for prod)
- Log Analytics on `PerGB2018` SKU — pay-per-use, no reservation lock-in
- No unnecessary resources deployed by default (Key Vault is the only optional add-on)

### ❌ Gaps
- No budget alert deployed — no spend visibility or threshold notification. **Add an `azurerm_consumption_budget_resource_group` resource.**
- No lifecycle management policy on storage containers — archive-tier data (raw zone) is kept at Hot tier indefinitely. **Add an `azurerm_storage_management_policy` to tier raw data to Cool after 30 days and Archive after 90 days.**

---

## Operational Excellence

### ✅ Compliant
- Full Terraform IaC — resource group, storage, monitoring, Key Vault, RBAC all in separate `.tf` files
- Storage diagnostic settings deployed **unconditionally** — `StorageRead`, `StorageWrite`, `StorageDelete` logs + `Transaction` metrics always sent to Log Analytics
- Application Insights workspace-linked and always deployed
- `random_string` suffix on all resource names — prevents naming collisions across environments
- Input variable validations on `environment`, `storage_replication_type`, `storage_access_tier`, `log_retention_days`
- `terraform.tfvars.example` present

### ❌ Gaps
- Key Vault diagnostic settings are **conditional** (`count = var.enable_key_vault ? 1 : 0`) — correct dependency, but this means Key Vault audit trail is only active when Key Vault is enabled. Document this dependency explicitly in README. *(Not a hard gap — logic is correct.)*

---

## Performance Efficiency

### ✅ Compliant
- ADLS Gen2 with HNS — scales to exabytes; purpose-built for analytics
- Four logical containers (`raw`, `curated`, `consumption`, `archive`) — zone-based partitioning reduces hot-path contention
- Parameterised container names — can be extended without code change
- `account_kind = "StorageV2"` — enables all performance tiers and features
- `access_tier` parameterised (`Hot`/`Cool`) — caller can match workload access pattern

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `shared_access_key_enabled = true` | Set `shared_access_key_enabled = false` in `storage.tf` | [ ] |
| High | No managed identity on storage account | Add `identity { type = "SystemAssigned" }` block to `azurerm_storage_account.main` | [ ] |
| High | Key Vault purge protection disabled | Set `purge_protection_enabled = true` in `key-vault.tf` | [ ] |
| Medium | Storage replication defaults to LRS | Change `default = "LRS"` to `"ZRS"` in `variables.tf`; document GRS for prod | [ ] |
| Medium | Soft delete retention too short | Increase blob and container delete retention to 30 days in `storage.tf` | [ ] |
| Medium | Key Vault soft delete retention too short | Set `soft_delete_retention_days = 90` in `key-vault.tf` | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` resource | [ ] |
| Low | No storage lifecycle policy | Add `azurerm_storage_management_policy` for Cool/Archive tiering | [ ] |
| Low | No Monitor alert rules | Add alert rules for failed auth and storage capacity | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | 55% / — | Migrated from CAF_ASSESSMENTS/DATA_LAKE_REFERENCE_ARCHITECTURE_ASSESSMENT. Original Phase 5 audit against Bicep. |
| B | 2026-09-30 | IBM Bob | ~66% / ~83% | Full 5-pillar refresh against actual Terraform IaC. Corrected inflated Rev A score. Identified shared-key, managed identity, purge-protection, and replication gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The Rev A assessment was written against Bicep templates that include Cosmos DB, full VNet/NSG, and private endpoints — components **not present** in the Terraform implementation. Scores are not comparable across revisions.
- The storage account does not include private endpoint or VNet integration in the Terraform. For production deployments requiring network isolation, add a VNet, subnet, and `azurerm_private_endpoint` for the storage account.
- Key Vault diagnostics are conditional on `enable_key_vault = true` — this is correct Terraform dependency logic, not a gap.
