# CAF Assessment — Azure Storage Account Secure

**Last assessed:** 2026-09-30
**Pattern:** `storage/azure-storage-account-secure/`
**Source:** https://learn.microsoft.com/en-us/azure/storage/common/security-recommendations

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 5/6 | ✅ 6/6 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 4/5 |
| Operational Excellence | ⚠️ Partial 3/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 4/4 | ✅ 4/4 |

**Sandbox score:** ~76% — strong security baseline, monitoring gap
**Production score (hardening applied):** ~92% — excellent after diagnostic settings

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `environment` | `"prod"` | Drives naming | Dev/test separation |

---

## Reliability

### ✅ Compliant
- `account_replication_type = "GRS"` — geo-redundant by default; excellent choice for a "secure" baseline
- Blob versioning enabled (`versioning_enabled = true`) — point-in-time recovery
- Change feed enabled — audit trail of blob mutations
- Soft delete on blobs (30 days) and containers (30 days) — well above minimum 7-day recommendation
- Log Analytics workspace always deployed

### ❌ Gaps
- No availability zone (`ZRS` or `GZRS`) — `GRS` does not provide AZ redundancy within primary region. **Change default to `GZRS` for zone + geo redundancy in production.**

---

## Security

### ✅ Compliant
- `min_tls_version = "TLS1_2"` — enforced
- `allow_nested_items_to_be_public = false` — no anonymous blob access
- `shared_access_key_enabled = false` — **excellent** — RBAC-only access enforced
- `identity { type = "SystemAssigned" }` — managed identity present
- `network_rules { default_action = "Deny", bypass = ["AzureServices"] }` — deny by default
- All 6 CAF tags present (`DataClassification = "confidential"`)
- Blob versioning + change feed + soft delete = strong data protection

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` — `StorageRead`, `StorageWrite`, `StorageDelete` logs not captured despite Log Analytics workspace being deployed. **Add diagnostic settings targeting `${azurerm_storage_account.this.id}/blobServices/default`.**

---

## Cost Optimization

### ✅ Compliant
- `GRS` replication — appropriate cost/durability tradeoff for a secure baseline
- `Standard` tier — no over-provisioned premium
- Log Analytics on `PerGB2018`

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- No lifecycle management policy — data stays in Hot tier indefinitely. **Add `azurerm_storage_management_policy` to tier to Cool after 30 days.**

---

## Operational Excellence

### ✅ Compliant
- `shared_access_key_enabled = false` enforced at IaC level — key security control is code-enforced
- Log Analytics workspace deployed unconditionally
- CAF naming: `rg-secure-storage-${env}`, `log-storage-${env}`
- All 6 CAF tags applied

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` despite Log Analytics being present. This is the single biggest gap — the workspace is deployed but nothing routes to it. **Add diagnostic settings immediately.**
- No outputs for `storage_account_name` or `primary_blob_endpoint` — only `storage_account_id` exported. **Add name and endpoint outputs for downstream consumers.**

---

## Performance Efficiency

### ✅ Compliant
- `Standard` tier with `GRS` — balanced performance and durability
- `change_feed_enabled` — enables event-driven processing patterns
- `StorageV2` kind implied by defaults — supports all tiers and features
- `network_rules` with `AzureServices` bypass — workloads can access without public routing

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No diagnostic settings | Add `azurerm_monitor_diagnostic_setting` routing `StorageRead/Write/Delete` + `Transaction` metrics to Log Analytics in `main.tf` | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No lifecycle policy | Add `azurerm_storage_management_policy` for Cool tiering | [ ] |
| Low | GRS vs GZRS | Default to `GZRS` in variables for AZ + geo redundancy | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~65% / — | Migrated from CAF_ASSESSMENTS/STORAGE_ACCOUNT_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~76% / ~92% | Full 5-pillar refresh against actual Terraform. Strong security posture confirmed; diagnostic settings gap identified as primary issue. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `DataClassification = "confidential"` and `ManagedBy = "terraform"` use lowercase — fix for consistency with other patterns.
- This is one of the better-implemented patterns in the repo: `shared_access_key_enabled = false`, system identity, deny-by-default network rules, and 30-day soft delete are all production-grade defaults.
- The only substantive gap is the missing diagnostic settings — the Log Analytics workspace is already deployed, so this is a one-resource fix.
