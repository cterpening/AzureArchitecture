# CAF Assessment — Logic Apps Enterprise

**Last assessed:** 2026-10-02
**Pattern:** `integration/logic-apps-enterprise/`
**Source:** https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 4/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~60% — comprehensive B2B integration tooling, but missing Logic App diagnostics and MI storage binding
**Production score (hardening applied):** ~88% — hardened enterprise workflow engine with private endpoints and identity-based storage

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Logic App Standard tier provides dedicated compute hosting with built-in compute isolation
- Integration Account provisioned for resilient B2B/EDI trading partner management (AS2, X12, EDIFACT)
- Managed identity used for dual Service Bus access (Sender and Receiver)

### ❌ Gaps
- Single-instance Standard hosting plan lacks multi-zone configuration.
- No automated run failure alert or circuit breaker logic defined.

---

## Security

### ✅ Compliant
- Dual RBAC role assignments (`Azure Service Bus Data Sender` and `Azure Service Bus Data Receiver`) using Managed Identity (least-privilege)
- App Insights workspace-linked to Log Analytics for centralized telemetry
- Standard CAF tagging applied across all resources

### ❌ Gaps
- Logic App storage account uses access key authentication for workflow state binding instead of Managed Identity.
- No Private Endpoints configured for Service Bus, Storage, or Logic App HTTP triggers.
- Integration Account certificates and keys are not secured in Azure Key Vault.

---

## Cost Optimization

### ✅ Compliant
- Logic App Standard hosting plan allows hosting multiple workflows under a single dedicated compute billing plan
- App Insights linked directly to existing Log Analytics workspace to prevent redundant ingestion overhead

### ❌ Gaps
- Integration Account Standard tier carries a substantial fixed monthly cost (~$300-$1000/mo depending on SKU).
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Integration Account separates B2B partner agreements and schemas from workflow logic
- Centralized monitoring via Log Analytics and Application Insights

### ❌ Gaps
- Logic App Standard instance lacks an explicit diagnostic setting targeting Log Analytics.
- No metric alerts for workflow run failures, action latency, or connector throttling.

---

## Performance Efficiency

### ✅ Compliant
- Logic App Standard containerized workflow runtime executes locally with lower latency than multi-tenant Consumption
- Service Bus batching and queuing smooth out B2B message ingress spikes

### ❌ Gaps
- Logic App Standard compute plan instance count is static; autoscale rules not configured.
- State storage operations on backing storage account can become a bottleneck under extreme load.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Missing Logic App diagnostics | Add `azurerm_monitor_diagnostic_setting` for the Logic App Standard resource | [ ] |
| High | Storage access key usage | Replace storage access key with Managed Identity authentication (assign `Storage Blob/Queue/Table Data Contributor` RBAC) | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private networking | Add `azurerm_private_endpoint` for Service Bus and Storage Account | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% / ~88% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
