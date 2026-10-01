# CAF Assessment — AI Document Intelligence

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/ai-document-intelligence/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 19/30 checks passed (~63%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity with granular RBAC role assignments
- Key Vault with purge protection enabled
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoints on any resource (Cognitive, Storage, Key Vault) — all publicly accessible
- No availability zone configuration
- No geo-redundant deployment or failover strategy

---

## Security

### ✅ Compliant
- User-assigned managed identity with precise RBAC assignments (Cognitive Services User, Storage Blob Data Contributor, Key Vault Secrets User)
- Key Vault configured with RBAC authorization mode and purge protection
- Storage containers explicitly set to private access
- All 6 mandatory CAF tags present
- Diagnostic settings with audit logs to Log Analytics

### ❌ Gaps
- No VNet, NSG, or private endpoints — Cognitive account, Storage, and Key Vault all publicly reachable
- Storage account public network access not explicitly disabled
- Missing diagnostic settings on Storage Account and Key Vault (only Cognitive account has diagnostics)

---

## Cost Optimization

### ✅ Compliant
- Standard S0 SKU (no over-provisioned tier)
- Log Analytics on PerGB2018
- Storage account uses Standard LRS (cost-appropriate for dev/sandbox)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No quota or usage alerts on Document Intelligence API calls

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Cognitive account routing audit logs to Log Analytics
- All 6 CAF tags present and consistently applied
- User-assigned identity name follows CAF naming convention
- Key Vault RBAC authorization — no legacy access policies

### ❌ Gaps
- No diagnostic settings on Storage Account or Key Vault (partial coverage)

---

## Performance Efficiency

### ✅ Compliant
- User-assigned managed identity avoids credential management overhead
- Standard S0 SKU supports concurrent API calls
- Storage containers pre-provisioned for document ingestion

### ❌ Gaps
- No VNet/subnet deployment — latency unoptimized for private workload scenarios
- No throughput or latency monitoring alerts
- No lifecycle management on storage for processed document archival

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No network isolation | Add `azurerm_virtual_network`, `azurerm_subnet`, and `azurerm_private_endpoint` for Cognitive account, Storage, and Key Vault; set `network_acls { default_action = "Deny" }` on storage |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Missing diagnostic settings | Add `azurerm_monitor_diagnostic_setting` for Storage Account (blob service) and Key Vault |
| Low | No lifecycle policy | Add `azurerm_storage_management_policy` for Cool tiering of processed documents |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% | Initial assessment. Strong RBAC/identity posture; network isolation is the primary gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The RBAC structure is well-designed — user-assigned identity with scoped role assignments is the recommended pattern.
- Network isolation is the most impactful gap: all three services (Cognitive, Storage, Key Vault) should be PE-protected for production use.
