# CAF Assessment — Network Watcher

**Last assessed:** 2026-10-02
**Pattern:** `networking/network-watcher/`
**Source:** https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 2/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 10/28 checks passed (~36%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic setting wired (for Network Watcher)

### ❌ Gaps
- `main.tf` is a near-empty stub — `azurerm_network_watcher` resource not present
- No flow log storage account defined
- No `azurerm_network_watcher_flow_log` resource

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Core `azurerm_network_watcher` resource absent from `main.tf`
- No NSG flow log storage account
- No VNet or NSG defined — nothing to monitor
- No Log Analytics workspace created in this file

---

## Cost Optimization

### ✅ Compliant
- Log Analytics implied by diagnostic settings

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Network Watcher traffic analytics has data ingestion costs

---

## Operational Excellence

### ✅ Compliant
- Diagnostic setting reference present
- All 6 CAF tags present

### ❌ Gaps
- Core resources absent — pattern is a stub

---

## Performance Efficiency

### ✅ Compliant
- Network Watcher traffic analytics enables network performance visibility

### ❌ Gaps
- No resources implemented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_network_watcher`, `azurerm_storage_account` (flow logs, TLS 1.2), `azurerm_log_analytics_workspace`, `azurerm_network_watcher_flow_log` (v2, 10-min traffic analytics) to `main.tf` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No NSG to monitor | Add at least one `azurerm_network_security_group` for demonstration; NSGs are typically pre-existing in hub-spoke topologies |
| Low | No connection monitor | Add `azurerm_network_connection_monitor` for end-to-end latency and connectivity monitoring |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~36% | Initial assessment. Stub pattern — Network Watcher and flow log resources not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `networking/nat-gateway-secure-egress` pattern contains a complete Network Watcher + flow log implementation — use it as a reference when completing this stub.
- Flow log v2 with traffic analytics should be the default — v1 is being deprecated.
