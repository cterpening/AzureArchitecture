# CAF Assessment — Multi-Region Web Application

**Last assessed:** 2026-09-29
**Pattern:** `web/multi-region-web-app/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/app-service-web-app/multi-region
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardened) |
|---|---|---|
| Reliability | ✅ 7/8 | ✅ 8/8 |
| Security | ⚠️ Partial 5/8 | ✅ 7/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/6 | ✅ 6/6 |

**Sandbox score:** ~75%
**Production score:** ~91%

---

## Reliability

### ✅ Compliant
- Multi-region deployment (primary + secondary App Service Plans)
- Azure Front Door for global load balancing and failover
- System-assigned managed identity on App Services
- Diagnostic settings on Front Door, App Services, SQL
- Health probe configured on Front Door
- Traffic Manager / Front Door routing policies

### ❌ Gaps
- No availability zone configuration on App Service Plans

---

## Security

### ✅ Compliant
- System-assigned managed identity
- Key Vault for connection strings
- Diagnostic settings on all resources
- All 6 mandatory CAF tags with defaults
- Front Door WAF policy (detection mode by default)

### ❌ Gaps
- WAF in Detection mode by default — should be Prevention for production
- No private endpoints on App Services (internet-facing)
- No RBAC role assignments explicit in IaC

---

## Cost Optimization

### ✅ Compliant
- App Service Plan SKU variable-driven
- SQL Database SKU configurable
- Secondary region uses same SKU (cost documented)

### ❌ Gaps
- No budget alert (two regions doubles baseline App Service cost)
- No autoscale on App Service Plans
- Front Door premium SKU cost not documented vs Standard

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings across Front Door, App Services, SQL, Key Vault
- Log Analytics workspace
- All 6 CAF tags present
- README and ARCHITECTURE.md present

### ❌ Gaps
- No alert on Front Door failover events or origin health

---

## Performance Efficiency

### ✅ Compliant
- Front Door CDN for global edge caching
- Multi-region reduces latency for geographically distributed users
- SQL geo-replication for read scale-out

### ❌ Gaps
- No autoscale on App Service Plans

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | WAF in Detection mode | Set `mode = "Prevention"` on WAF policy for production |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — 2× regions doubles cost |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` for both App Service Plans |
| Medium | No AZ config | Add `zone_redundant = true` to App Service Plans |
| Medium | No RBAC | Add explicit `azurerm_role_assignment` for Key Vault access |
| Low | No Front Door alert | Add metric alert for origin health degradation |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 75% / 91% | Initial assessment. Phase 5 partial data incorporated. No IaC changes — gaps in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
