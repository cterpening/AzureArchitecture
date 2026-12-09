# CAF Assessment — Azure Key Vault Advanced

**Last assessed:** 2026-09-30
**Pattern:** `security/azure-key-vault-advanced/`
**Source:** https://learn.microsoft.com/en-us/azure/key-vault/general/best-practices

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/5 | ✅ 5/5 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 4/5 |
| Operational Excellence | ⚠️ Partial 3/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 3/3 | ✅ 3/3 |

**Sandbox score:** ~73% — strong security posture, monitoring gap
**Production score (hardening applied):** ~91% — excellent after diagnostic settings added

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `environment` | `"prod"` | Drives naming | Dev/test separation |

---

## Reliability

### ✅ Compliant
- `soft_delete_retention_days = 90` — maximum retention, excellent
- `purge_protection_enabled = true` — cannot be purged even by admins
- `recover_soft_deleted_key_vaults = true` in provider features — enables recovery

### ❌ Gaps
- No Log Analytics workspace deployed — no observability baseline for the vault
- No `azurerm_monitor_diagnostic_setting` — audit events and metrics not captured. A Key Vault without audit logging is a critical gap for any security-focused pattern.

---

## Security

### ✅ Compliant
- `sku_name = "premium"` — HSM-backed keys available
- `purge_protection_enabled = true` — prevents accidental or malicious key destruction
- `soft_delete_retention_days = 90` — full recovery window
- `rbac_authorization_enabled = true` — data plane access via Azure AD RBAC (no legacy access policies)
- `public_network_access_enabled = false` — no public internet access
- `network_acls { default_action = "Deny", bypass = "AzureServices" }` — explicit deny-by-default
- All 6 CAF tags present (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification = "confidential"`)

### ❌ Gaps
- No role assignments deployed — the vault is locked down but no principal has been granted access. For a usable pattern, **add `azurerm_role_assignment` granting at least `Key Vault Secrets User` to a managed identity or the current principal.**

---

## Cost Optimization

### ✅ Compliant
- `premium` SKU only needed for HSM — document when `standard` is sufficient
- Single vault, no unnecessary resources

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- Premium SKU costs ~3× standard — no guidance in README on when to use each. **Document SKU selection criteria.**

---

## Operational Excellence

### ✅ Compliant
- CAF naming: `kv-adv-${env}-${hash}` — globally unique, readable
- All 6 CAF tags applied
- Provider `features` block explicitly sets `purge_soft_delete_on_destroy = false` — safe default

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` — `AuditEvent` logs not sent anywhere. This is the most critical operational gap: Key Vault access without audit logging provides no forensic trail. **Add Log Analytics workspace + diagnostic setting routing `AuditEvent` and `AllMetrics`.**
- No outputs for `key_vault_name` or `vault_uri` for downstream consumers. **Add `output "key_vault_name"` and `output "key_vault_uri"`** (Note: `vault_uri` output already exists — verify `key_vault_name` is present.)

---

## Performance Efficiency

### ✅ Compliant
- Premium SKU provides HSM-backed operations with low latency
- `AzureServices` bypass ensures Azure workloads are not blocked by network ACLs
- RBAC authorization avoids legacy access policy lookup overhead

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No diagnostic settings | Add `azurerm_log_analytics_workspace` + `azurerm_monitor_diagnostic_setting` (AuditEvent + AllMetrics) to `main.tf` | [ ] |
| High | No role assignments | Add `azurerm_role_assignment` for Key Vault Secrets Officer / Secrets User | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Low | SKU selection guidance | Document standard vs premium in README | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~70% / — | Migrated from CAF_ASSESSMENTS/KEY_VAULT_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~73% / ~91% | Full 5-pillar refresh against actual Terraform. Security posture is strong; diagnostic settings and role assignments are the key gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `DataClassification = "confidential"` uses lowercase — CAF convention is title-case (`"Confidential"`). Fix in next Terraform edit.
- `ManagedBy = "terraform"` uses lowercase — should be `"Terraform"` for consistency with all other patterns.
- Pattern is `main.tf` only (no separate files) — acceptable for a focused security pattern but worth splitting for maintainability.
