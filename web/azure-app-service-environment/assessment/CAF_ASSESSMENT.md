# CAF Assessment — Azure App Service Environment

**Last assessed:** 2026-10-02
**Pattern:** `web/azure-app-service-environment/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 14/24 total checks passed (~58%)

---

## Reliability

### ✅ Compliant
- App Service Environment v3 provisioned in a dedicated virtual network subnet (`azurerm_app_service_environment_v3.this`).
- Isolated App Service Plan SKU (`I1v2`) providing dedicated, single-tenant hosting infrastructure.
- Subnet delegation configured specifically for `Microsoft.Web/hostingEnvironments`.

### ❌ Gaps
- Single-region deployment without secondary disaster recovery ASE or multi-region routing.
- ASE zone redundancy (`zone_redundant = true`) is not explicitly enabled.

---

## Security

### ✅ Compliant
- Internal Load Balancing (ILB) mode configured (`internal_load_balancing_mode = "Web, Publishing"`), keeping endpoints off the public internet.
- Virtual network subnet isolation restricting ASE access to internal private network traffic.
- User-assigned managed identity created for management access (`azurerm_user_assigned_identity.main`).
- Diagnostic setting configured to stream all logs and metrics to Log Analytics (`azurerm_monitor_diagnostic_setting.main`).

### ❌ Gaps
- No Network Security Group (NSG) attached to the ASE subnet to enforce microsegmentation.
- No customer-managed key (CMK) encryption enabled for ASE disk encryption or Key Vault integration.

---

## Cost Optimization

### ✅ Compliant
- Isolated v2 SKU provides predictable hosting costs for dense enterprise workloads without separate stamp fees.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- ASEv3 has a minimum baseline cost (Isolated tier); no autoscaling policies defined for App Service Plan instances.
- No automated dev/test schedule or off-hours scaling.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Diagnostic setting captures all ASE v3 logs and metrics (`category_group = "allLogs"`).
- Consistent tagging applied across all resources (`local.tags`).

### ❌ Gaps
- No private DNS zone configured for ILB ASE custom domain resolution.
- Hardcoded naming in diagnostic settings creates coupling risks (`rg-ase-prod`).

---

## Performance Efficiency

### ✅ Compliant
- Dedicated compute and network isolation (I1v2) ensures no noisy-neighbor impact.
- High-throughput internal routing over dedicated Azure virtual network.
- Diagnostic metrics enabled for compute utilization and latency monitoring.

### ❌ Gaps
- No autoscale rules (`azurerm_monitor_autoscale_setting`) defined for the Isolated v2 plan.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Missing Private DNS Zone | Provision `azurerm_private_dns_zone` linked to the VNet for ASE domain resolution | [ ] |
| Medium | Subnet NSG missing | Associate an NSG with subnet delegation to harden inbound/outbound traffic | [ ] |
| Medium | Zone redundancy missing | Set `zone_redundant = true` on `azurerm_app_service_environment_v3` | [ ] |
| Low | Autoscale setting | Add `azurerm_monitor_autoscale_setting` for the Isolated v2 plan | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Note: Resource group reference in `azurerm_user_assigned_identity` uses `azurerm_resource_group.main.name` while RG resource is declared as `this`._
