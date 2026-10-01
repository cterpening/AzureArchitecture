# CAF Assessment — Azure Data Factory

**Last assessed:** 2026-10-02
**Pattern:** `data/azure-data-factory/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ❌ Gaps | 1/4 |
| Security | ❌ Gaps | 2/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ⚠️ Partial | 3/5 |
| Performance Efficiency | ❌ Gaps | 1/3 |

**Overall:** ⚠️ Partial — 7/20 checks passed (~50%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity provisioned

### ❌ Gaps
- No managed VNet (`managed_virtual_network_enabled`) — integration runtime runs in shared network
- No linked services defined; pipeline connectivity cannot be validated
- Public network access not disabled — factory endpoint exposed

---

## Security

### ✅ Compliant
- System-assigned managed identity for downstream authentication
- Diagnostic settings forwarded to Log Analytics Workspace

### ❌ Gaps
- `managed_virtual_network_enabled` not set to `true`
- No `azurerm_data_factory_managed_private_endpoint` for source or sink stores
- `public_network_access_enabled` not set to `false`

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No activity-run cost tagging or pipeline monitoring for runaway executions
- No guidance on integration runtime size and concurrency limits

---

## Operational Excellence

### ✅ Compliant
- System-assigned managed identity reduces credential surface
- Diagnostic settings enable pipeline monitoring in Log Analytics
- CAF-consistent tags applied

### ❌ Gaps
- No linked services in Terraform — pipeline definition incomplete
- No alert rule for pipeline failure or long-running activities

---

## Performance Efficiency

### ✅ Compliant
- System-assigned MI enables low-latency managed private endpoint connections

### ❌ Gaps
- No managed VNet — copy activities route through shared runtime
- No integration runtime sizing guidance for high-throughput workloads

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Managed VNet not enabled | Set `managed_virtual_network_enabled = true` on `azurerm_data_factory` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No managed private endpoints | Add `azurerm_data_factory_managed_private_endpoint` for each source/sink |
| Low | Public access not restricted | Set `public_network_access_enabled = false` |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% | Initial assessment. |
