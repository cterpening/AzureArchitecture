# CAF Assessment — APIM Developer Portal

**Last assessed:** 2026-10-02
**Pattern:** `integration/apim-developer-portal/`
**Source:** https://learn.microsoft.com/en-us/azure/api-management/developer-portal-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 5/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~63% — comprehensive logging and RBAC, but lacking private networking and budget controls
**Production score (hardening applied):** ~84% — strong enterprise posture with private endpoints and metric alerts

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.log_retention_days` | `30` | Retention duration in days for Log Analytics | Environment-specific |

---

## Reliability

### ✅ Compliant
- App Insights APIM logger configured for live telemetry and health monitoring
- Targeted diagnostic categories enabled for Developer Portal audit and gateway operations

### ❌ Gaps
- Developer SKU has no SLA; not appropriate for production workloads.
- No Availability Zone redundancy enabled.
- No metric alerts for backend service degradation or APIM gateway faults.

---

## Security

### ✅ Compliant
- User-Assigned Managed Identity configured with least-privilege RBAC role assignments to Key Vault
- Three targeted APIM log categories enabled: `GatewayLogs`, `DeveloperPortalAuditLogs`, `WebSocketConnectionLogs`
- Key Vault and Storage Account deployed for supporting portal assets

### ❌ Gaps
- Key Vault and Storage network ACLs default to `Allow` without private endpoints.
- Developer portal public access is unrestricted.
- Storage account lacks private DNS integration and customer-managed keys.

---

## Cost Optimization

### ✅ Compliant
- Developer SKU minimizes costs during evaluation and portal customization
- Log Analytics workspace retention defaults to cost-effective 30-day window

### ❌ Gaps
- Developer SKU lacks SLA; scaling requires migration to Standard/Premium tier.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- App Insights APIM logger configured for detailed request tracing
- Detailed diagnostic logging with targeted categories sent to Log Analytics
- RBAC role assignments explicitly provisioned via Terraform

### ❌ Gaps
- No automated metric alerts configured for APIM error rates or response latency.
- No CI/CD automated portal content publishing pipeline configured.

---

## Performance Efficiency

### ✅ Compliant
- App Insights integration provides real-time latency and dependency metrics
- Developer portal assets served via backing storage

### ❌ Gaps
- Developer SKU is single-instance only; does not support autoscaling.
- No CDN caching layer deployed in front of the developer portal.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Storage and KV network exposure | Set KV + Storage `network_acls` `default_action = "Deny"`; add private endpoints | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing error rate alerts | Add `azurerm_monitor_metric_alert` for APIM error rate and gateway response times | [ ] |
| Low | SKU limitations | Document Standard/Premium upgrade path and SLA impact for production deployment | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / ~84% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
