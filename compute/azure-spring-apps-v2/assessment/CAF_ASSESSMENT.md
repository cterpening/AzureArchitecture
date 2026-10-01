# CAF Assessment — Azure Spring Apps v2

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-spring-apps-v2/`
**Source:** https://learn.microsoft.com/en-us/azure/spring-apps/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 4/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 22/33 checks passed (~67%)

---

## Reliability

### ✅ Compliant
- Standard S0 multi-instance Java deployment with active deployment assignment
- System-assigned managed identity with Key Vault Secrets User RBAC
- Diagnostic settings to Log Analytics
- Key Vault for secret management

### ❌ Gaps
- `purge_protection_enabled = false` on Key Vault — should be enabled for production
- No VNet injection (public ingress enabled)
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity with Key Vault Secrets User RBAC (secretless)
- Key Vault RBAC authorization mode
- Public log stream disabled
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- `purge_protection_enabled = false` on Key Vault
- No VNet injection — Spring Apps service endpoint is public
- No private endpoint for Key Vault
- Public ingress still accessible without WAF

---

## Cost Optimization

### ✅ Compliant
- Standard S0 SKU with autoscale capability
- Java 17 deployment (efficient runtime)
- Log Analytics on PerGB2018
- Configurable instance count

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No autoscale configured (`azurerm_monitor_autoscale_setting` absent)

---

## Operational Excellence

### ✅ Compliant
- Active deployment assignment pattern (supports blue/green)
- Diagnostic settings on Spring Cloud Service
- Key Vault RBAC authorization mode
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for app failures or high memory/CPU

---

## Performance Efficiency

### ✅ Compliant
- Java 17 runtime + configurable CPU/memory allocation
- Standard S0 supports multiple instances
- Active deployment assignment enables zero-downtime updates

### ❌ Gaps
- No autoscale policy on service instances
- Public ingress without CDN for static asset caching

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Key Vault purge protection | Set `purge_protection_enabled = true` on Key Vault |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` for Spring Apps instances |
| Medium | No VNet injection | Add VNet + subnets + `network.service_runtime_subnet_id` and `app_subnet_id` |
| Low | No Key Vault PE | Add `azurerm_private_endpoint` for Key Vault after VNet is added |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% | Initial assessment. Production-ready Spring Apps pattern; Key Vault purge protection and budget alert are primary fixes. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the more mature Spring Apps pattern compared to `compute/azure-spring-apps` — use v2 as the production reference.
- Key Vault purge protection is a one-line fix with significant production implications.
