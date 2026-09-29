# CAF Assessment — App Service Landing Zone

**Last assessed:** 2026-09-29
**Pattern:** `web/app-service-landing-zone/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ⚠️ Partial 5/8 | ✅ 7/8 |
| Security | ✅ 7/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 4/6 | ✅ 5/6 |

**Sandbox score:** ~75%
**Production score:** ~90%

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on App Service
- RBAC role assignments (Key Vault, Storage)
- Diagnostic settings on App Service, App Service Plan, Key Vault
- Log Analytics workspace
- Application Insights connected

### ❌ Gaps
- No availability zone configuration on App Service Plan (zone_redundant = false by default)
- No autoscale on App Service Plan (fixed instance count)
- No deployment slot for zero-downtime deployments
- No SQL geo-replication configured

---

## Security

### ✅ Compliant
- System-assigned managed identity
- RBAC role assignments
- Key Vault with RBAC, soft delete, purge protection
- All 6 mandatory CAF tags with defaults
- Diagnostic settings comprehensive
- HTTPS-only enforced on App Service
- Minimum TLS 1.2

### ❌ Gaps
- No private endpoint on App Service (publicly accessible)

---

## Cost Optimization

### ✅ Compliant
- App Service Plan SKU variable-driven
- SQL Database SKU configurable
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert
- No autoscale to scale down during off-peak hours
- Premium SKU required for VNet integration and zone redundancy — cost not documented

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on App Service, Plan, SQL, Key Vault
- Application Insights with sampling
- All 6 CAF tags present
- README and ARCHITECTURE.md present

### ❌ Gaps
- No alert on App Service HTTP 5xx or response time threshold

---

## Performance Efficiency

### ✅ Compliant
- App Service Plan SKU configurable
- Application Insights for performance monitoring
- SQL elastic pool option available

### ❌ Gaps
- No autoscale policy configured
- No CDN/Front Door for edge caching

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No autoscale | Add `azurerm_monitor_autoscale_setting` for App Service Plan |
| Medium | No AZ config | Add `zone_redundant = true` variable (requires Premium SKU) |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for App Service + SQL |
| Medium | No deployment slot | Add `azurerm_app_service_slot` for staging/production swap |
| Low | No 5xx alert | Add `azurerm_monitor_metric_alert` for HTTP 5xx rate |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 75% / 90% | Initial assessment. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
