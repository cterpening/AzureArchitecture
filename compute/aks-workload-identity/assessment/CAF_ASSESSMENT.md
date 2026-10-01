# CAF Assessment — AKS Workload Identity

**Last assessed:** 2026-10-02
**Pattern:** `compute/aks-workload-identity/`
**Source:** https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 18/30 checks passed (~60%)

---

## Reliability

### ✅ Compliant
- OIDC federation (`azurerm_federated_identity_credential`) eliminates stored secrets
- AKS diagnostic settings to Log Analytics
- Key Vault with RBAC authorization

### ❌ Gaps
- `purge_protection_enabled = false` on Key Vault — unacceptable for production
- Node pool autoscaling disabled (static 2 nodes)
- No private endpoint for Key Vault

---

## Security

### ✅ Compliant
- Native Azure AD Workload Identity with OIDC federation (no stored secrets)
- `azurerm_federated_identity_credential` eliminates pod-level secret management
- Key Vault with RBAC authorization mode
- All 6 mandatory CAF tags present

### ❌ Gaps
- `purge_protection_enabled = false` on Key Vault — critical security gap
- No private endpoint for Key Vault
- AKS not private cluster
- No network policy

---

## Cost Optimization

### ✅ Compliant
- Minimal resource footprint (AKS + Key Vault only)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Node autoscaling disabled — no right-sizing

---

## Operational Excellence

### ✅ Compliant
- Workload identity pattern fully implemented (OIDC issuer, federated credential, service account annotation reference)
- AKS diagnostic settings comprehensive (`allLogs`)
- RBAC role assignment explicitly defined
- All 6 CAF tags present

### ❌ Gaps
- Key Vault purge protection disabled — must be enabled for production

---

## Performance Efficiency

### ✅ Compliant
- Workload identity removes token exchange overhead vs pod-mounted secrets
- Dedicated Key Vault for workload (no noisy neighbour)

### ❌ Gaps
- No autoscaling — static node count limits burst performance
- No private networking for Key Vault token exchange

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Key Vault purge protection disabled | Set `purge_protection_enabled = true` on `azurerm_key_vault` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No Key Vault PE | Add `azurerm_private_endpoint` for Key Vault + private DNS zone |
| Medium | No autoscaling | Add `enable_auto_scaling = true` with `min_count = 1; max_count = 5` on default node pool |
| Medium | AKS not private | Add `private_cluster_enabled = true` |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% | Initial assessment. Workload Identity pattern is excellent; Key Vault purge protection is a critical fix. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The OIDC workload identity implementation is a reference pattern for eliminating pod-level secrets — the `azurerm_federated_identity_credential` + service account annotation approach is the Microsoft-recommended path.
- `purge_protection_enabled = false` is the single most impactful fix — it is a one-line change with significant production security implications.
