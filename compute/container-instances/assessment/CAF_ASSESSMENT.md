# CAF Assessment — Container Instances

**Last assessed:** 2026-10-02
**Pattern:** `compute/container-instances/`
**Source:** https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/6 |
| Security | ✅ Compliant | 5/7 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 21/29 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- Private VNet subnet delegation (`Microsoft.ContainerInstance/containerGroups`)
- User-assigned managed identity for ACR Pull (no stored credentials)
- Diagnostic settings to Log Analytics
- Init container for pre-run setup

### ❌ Gaps
- Init container is unattached to VNet (`ip_address_type = "None"`) — inconsistency with web container's VNet placement
- No autoscale or multi-instance configuration for web container group

---

## Security

### ✅ Compliant
- Private VNet subnet delegation (no public IP on web container)
- User-assigned managed identity for ACR Pull (no registry credentials stored)
- RBAC role assignment for ACR Pull
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Init container `ip_address_type = "None"` — may need VNet access for initialization tasks
- No Key Vault for application secret injection

---

## Cost Optimization

### ✅ Compliant
- Pay-per-second billing for container groups
- Configurable CPU and memory per container
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Init + web container pattern (separation of concerns)
- Managed identity ACR pull (no registry credential management)
- Diagnostic settings on web container group
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for container restart events

---

## Performance Efficiency

### ✅ Compliant
- VNet-attached container group (private network path)
- Separate init container avoids startup latency in web container

### ❌ Gaps
- No multi-instance deployment option
- No CDN or Front Door in front of container endpoint

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Init container networking | Evaluate whether init container needs VNet access; if yes, change to `ip_address_type = "Private"` |
| Medium | No Key Vault | Add `azurerm_key_vault` + secret environment variable injection for application secrets |
| Low | No restart alert | Add `azurerm_monitor_metric_alert` for container restart count |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~72% | Initial assessment. Strong VNet + managed identity posture; budget alert is primary gap. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern (`compute/container-instances`) is more complete than `compute/azure-container-instances` — it has VNet delegation and managed identity pull. Use this as the reference implementation.
