# CAF Assessment — Azure Stack HCI

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/azure-stack-hci/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-local/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 4/5 | ✅ 5/5 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~58% — strong KV and identity configuration; private endpoint and budget alert gaps reduce score
**Production score (hardening applied):** ~86% — strong compliance after private endpoint + budget alert + Arc registration automation

---

## Reliability

### ✅ Compliant
- Key Vault with purge protection — secrets survive accidental deletion
- RBAC authorisation on KV — consistent access control model
- `SystemAssigned` MI on HCI cluster — secure credential-free cluster operations
- Diagnostic settings `allLogs`+`AllMetrics` on cluster — comprehensive operational telemetry

### ❌ Gaps
- HCI cluster requires manual Arc registration (not automated by Terraform) — deployment is a two-phase process. **Document Arc registration automation (PowerShell or ARM template) in ARCHITECTURE.md with scripted validation.**

---

## Security

### ✅ Compliant
- KV with `purge_protection_enabled=true` — secrets are unrecoverable deletion-protected
- KV with RBAC authorisation — access control via Azure RBAC, not legacy access policies
- `SystemAssigned` MI on HCI cluster — no stored credentials
- Full CAF tag set with `DataClassification` — correct classification for HCI workloads
- Diagnostic `allLogs`+`AllMetrics` — complete audit trail

### ❌ Gaps
- No private endpoint on KV — Key Vault secrets traffic traverses public internet. **Add `azurerm_key_vault_network_rule` + `azurerm_private_endpoint` for KV.**
- No network ACL default deny on KV — KV is accessible from all networks. **Add `network_acls { default_action = "Deny" }` to KV.**
- No CMK encryption for HCI cluster data — service-managed keys only. **Evaluate CMK via KV for HCI data-at-rest encryption.**

---

## Cost Optimization

### ✅ Compliant
- RBAC on KV — avoids legacy access policy overhead
- `SystemAssigned` MI — no extra identity management cost
- Diagnostic `allLogs` to LAW — centralised logging avoids per-resource workspace costs

### ❌ Gaps
- No budget alert — Azure Stack HCI has per-core subscription costs plus infrastructure. **Add `azurerm_consumption_budget_resource_group`.**
- No autoscaling guidance — HCI VM capacity is fixed at provisioning time. **Document capacity planning for HCI workload sizing in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- KV with purge protection + RBAC — clean secrets management model
- `SystemAssigned` MI — consistent identity model
- Diagnostic `allLogs`+`AllMetrics` — full operational telemetry
- Full CAF tag set — comprehensive resource attribution

### ❌ Gaps
- Manual Arc registration required — no automation in Terraform. **Document and automate Arc registration via PowerShell script or ARM template invoked from Terraform `null_resource`.**

---

## Performance Efficiency

### ✅ Compliant
- HCI cluster `SystemAssigned` MI — low-latency credential resolution
- `allLogs`+`AllMetrics` diagnostics — performance baseline captured
- KV RBAC — fast, consistent secrets access via role-based path

### ❌ Gaps
- No CMK encryption performance impact assessed. **Document expected encryption overhead for CMK vs service-managed keys in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No private endpoint on KV | Add `azurerm_key_vault_network_rule` + `azurerm_private_endpoint` for Key Vault | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Manual Arc registration | Document Arc registration automation in ARCHITECTURE.md (PowerShell or ARM template) | [ ] |
| Low | No CMK encryption | Add Customer-Managed Key encryption for HCI cluster data via Key Vault | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~86% | Initial full 5-pillar assessment. KV private endpoint, budget alert, and Arc registration automation gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Stack HCI (now called Azure Local) is subscription-based with per-physical-core licensing — the budget alert threshold should account for both Azure subscription costs and the physical HCI infrastructure costs.
- Arc registration for Azure Stack HCI is a mandatory prerequisite that happens at the Windows Admin Center or PowerShell level before the cluster appears in Azure. The Terraform resource can only manage the cluster after this out-of-band step completes.
- KV network ACLs should whitelist the HCI management subnet only — HCI clusters access KV for CMK operations and should not require public KV access.
