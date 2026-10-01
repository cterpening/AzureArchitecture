# CAF Assessment — Azure Purview

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-purview/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/4 |
| Security | ❌ Gaps | 1/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ⚠️ Partial | 2/4 |

**Overall:** ⚠️ Partial — 8/21 checks passed (~50%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity provisioned
- Diagnostic settings with allLogs forwarded to Log Analytics Workspace

### ❌ Gaps
- No private endpoints for portal, catalog, or scan sub-resources — scan traffic crosses public internet
- No managed scanning VNet resources configured

---

## Security

### ✅ Compliant
- System-assigned managed identity for service authentication

### ❌ Gaps
- No `azurerm_private_endpoint` for portal, catalog, or scan sub-resources
- `public_network_access_enabled` not set to `false`
- No managed virtual network for scan integration runtimes
- No IP firewall rules restricting Purview endpoint access

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No scan scheduling to avoid continuous capacity consumption
- No data map capacity unit guidance for right-sizing

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings with allLogs to Log Analytics Workspace
- System-assigned managed identity reduces credential surface
- CAF-consistent tags applied

### ❌ Gaps
- No managed scanning resources — scan jobs cannot complete without integration runtime
- No Event Hub wiring for scan status notifications

---

## Performance Efficiency

### ✅ Compliant
- System-assigned MI enables efficient authenticated scan connections
- Diagnostic telemetry supports scan performance analysis

### ❌ Gaps
- No managed VNet for scan integration runtime — scan throughput limited by public routing
- No guidance on data map capacity unit sizing for large source estates

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No private endpoints | Add `azurerm_purview_account_private_endpoint` for `portal` and `catalog` sub-resources |
| High | Public access enabled | Set `public_network_access_enabled = false` on `azurerm_purview_account` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No Event Hub scan notifications | Wire `azurerm_eventhub` to Purview for scan status event streaming |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% | Initial assessment. |
