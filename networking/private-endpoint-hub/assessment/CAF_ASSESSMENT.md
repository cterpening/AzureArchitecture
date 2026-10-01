# CAF Assessment — Private Endpoint Hub

**Last assessed:** 2026-10-02
**Pattern:** `networking/private-endpoint-hub/`
**Source:** https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/6 |
| Security | ✅ Compliant | 6/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 24/30 checks passed (~80%)

---

## Reliability

### ✅ Compliant
- Private endpoints for blob storage and Key Vault with DNS zone groups
- Hub-to-spoke VNet peering loop via `count`
- NSG on PE subnet with diagnostics
- User-assigned identity with RBAC role assignments (KV Secrets User + Storage Blob Data Reader)
- Key Vault with purge protection and RBAC authorization

### ❌ Gaps
- DNS zone links to spoke VNets not configured — private DNS zones only linked to hub VNet

---

## Security

### ✅ Compliant
- Private endpoints for both blob and Key Vault with DNS zone groups
- `private_endpoint_network_policies_enabled = false` on PE subnet
- NSG on PE subnet
- Key Vault with network Deny ACL, purge protection, and RBAC authorization
- Storage with `default_action = "Deny"`, no public blobs, TLS 1.2
- User-assigned identity with scoped RBAC (no over-privileged roles)
- All 6 mandatory CAF tags present

### ❌ Gaps
- No Key Vault diagnostic setting (NSG + storage have diagnostics but not Key Vault)

---

## Cost Optimization

### ✅ Compliant
- Standard LRS storage (cost-appropriate for hub connectivity)
- Log Analytics with NSG + storage diagnostic settings
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No lifecycle management on hub storage account

---

## Operational Excellence

### ✅ Compliant
- Hub-to-spoke peering via `count` loop (scalable pattern)
- NSG + storage diagnostics configured
- Private endpoint DNS zone groups (automatic DNS registration)
- All 6 CAF tags present

### ❌ Gaps
- No Key Vault diagnostic setting
- No DNS zone links to spoke VNets — spokes cannot resolve private endpoint FQDNs

---

## Performance Efficiency

### ✅ Compliant
- Private endpoints eliminate public internet traversal for blob and Key Vault
- VNet peering for low-latency hub-spoke connectivity
- DNS zone groups automate FQDN resolution

### ❌ Gaps
- No DNS zone links to spokes — private endpoint FQDNs only resolvable from hub VNet

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault diagnostics | Add `azurerm_monitor_diagnostic_setting` for Key Vault (AuditEvent + AllMetrics) |
| Medium | No DNS spoke links | Add `azurerm_private_dns_zone_virtual_network_link` for each spoke VNet (use `for_each` over spoke VNet ID variable) |
| Low | No lifecycle policy | Add `azurerm_storage_management_policy` for Cool tiering on hub storage account |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~80% | Initial assessment. Strongest private endpoint pattern in repo; DNS spoke links and budget alert are minor improvements. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is one of the highest-quality networking patterns in the repo — the PE + DNS zone group + NSG + Key Vault RBAC + scoped role assignments combination is a reference implementation.
- DNS zone links to spoke VNets are the single most impactful improvement: without them, spoke workloads cannot resolve private endpoint FQDNs.
