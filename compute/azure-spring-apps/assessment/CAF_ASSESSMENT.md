# CAF Assessment — Azure Spring Apps

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-spring-apps/`
**Source:** https://learn.microsoft.com/en-us/azure/spring-apps/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 13/28 checks passed (~46%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Spring Cloud App
- Diagnostic settings to Log Analytics

### ❌ Gaps
- Basic B0 SKU — no SLA, no VNet injection, no autoscale
- No availability zone configuration
- No multi-instance deployment

---

## Security

### ✅ Compliant
- System-assigned managed identity on Spring Cloud App
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Basic B0 SKU does not support VNet injection
- No Key Vault for application secrets
- No private endpoint for Spring Apps endpoint
- Public ingress enabled

---

## Cost Optimization

### ✅ Compliant
- Basic B0 SKU (lowest cost for sandbox/dev)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Basic B0 has no autoscale — cannot right-size for production demand

---

## Operational Excellence

### ✅ Compliant
- System-assigned identity for app
- Diagnostic settings on Spring Cloud Service
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for app failures or instance health

---

## Performance Efficiency

### ✅ Compliant
- Spring Cloud App with configurable instance count

### ❌ Gaps
- Basic B0 SKU: no autoscale, limited instance count
- No blue/green deployment configuration
- No custom domain or SSL configured

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Basic B0 SKU | Upgrade to Standard S0 for VNet injection, autoscale, and SLA |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` + `azurerm_role_assignment` (Key Vault Secrets User) for secret management |
| Medium | No VNet injection | After SKU upgrade, add VNet + subnets + `network.service_runtime_subnet_id` and `app_subnet_id` |
| Low | No autoscale | After SKU upgrade, add `azurerm_monitor_autoscale_setting` for Spring Apps |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% | Initial assessment. Basic B0 SKU limits all production capabilities — upgrade path documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Basic B0 is appropriate for sandbox/dev only. Production requires Standard S0 (minimum) for SLA, VNet injection, and autoscale.
- Consider `compute/azure-spring-apps-v2` which has Standard SKU, Key Vault integration, and Java deployment pipeline as the production reference.
