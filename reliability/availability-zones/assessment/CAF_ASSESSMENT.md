# CAF Assessment — Availability Zones

**Last assessed:** 2026-10-02
**Pattern:** `reliability/availability-zones/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ⚠️ Partial | 2/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 14/24 total checks passed (~58%)

---

## Reliability

### ✅ Compliant
- `azurerm_public_ip.lb` deployed with `zones = ["1", "2", "3"]` and `sku = "Standard"` — zone-redundant public IP
- `azurerm_lb` frontend IP configuration pinned to `zones = ["1", "2", "3"]` — zone-redundant Standard LB
- `azurerm_linux_virtual_machine_scale_set` has `zones = ["1", "2", "3"]` and `zone_balance = true` — instances spread evenly across zones
- `azurerm_redis_cache` deployed with `zones = ["1", "2"]` and Premium SKU — zone-redundant cache

### ❌ Gaps
- `azurerm_log_analytics_workspace` references `azurerm_resource_group.main` but the resource group is defined as `azurerm_resource_group.this` — likely a bug causing a plan-time error; consistent naming needed

---

## Security

### ✅ Compliant
- `azurerm_linux_virtual_machine_scale_set` has `identity { type = "SystemAssigned" }` — managed identity enabled
- Separate `snet-app` and `snet-lb` subnets provide network segmentation

### ❌ Gaps
- `azurerm_linux_virtual_machine_scale_set` has `disable_password_authentication = false` and `admin_password = "P@ssw0rd1234!"` hardcoded — **critical security issue**; use SSH keys and remove hardcoded credentials
- No NSG associated with `snet-app` or `snet-lb` subnets
- No private endpoints for Redis Cache
- No Key Vault for secret management
- No customer-managed key for VMSS OS disk encryption

---

## Cost Optimization

### ✅ Compliant
- `azurerm_linux_virtual_machine_scale_set` with `instances = 3` across zones provides right-sized baseline for the reference architecture

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- VMSS has no autoscale profile (`azurerm_monitor_autoscale_setting`) — fixed 3-instance count wastes cost during off-peak
- `azurerm_redis_cache` on Premium SKU without utilisation-based scaling consideration

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting` with `allLogs` and `AllMetrics` for VMSS
- `azurerm_log_analytics_workspace` deployed with `PerGB2018` SKU
- Resource naming consistently uses `var.workload` and `var.environment` locals

### ❌ Gaps
- Resource reference bug: `azurerm_log_analytics_workspace` references `.main` but VMSS resource uses `.this` — inconsistency indicates incomplete refactor
- No `azurerm_monitor_metric_alert` for VMSS CPU or memory thresholds
- No tagging validation for `Owner` and `DataClassification` variables (present in `locals.tags` but no validation)

---

## Performance Efficiency

### ✅ Compliant
- VMSS zone-balance distributes load evenly across zones `1`, `2`, `3`
- Standard LB with zone-redundant frontend provides lowest-latency routing to healthy zone instances
- `azurerm_redis_cache` Premium SKU with `redis_version = "6"` supports cluster mode and in-zone replication
- VMSS uses `Standard_D2s_v3` — appropriate for most general compute workloads

### ❌ Gaps
- _(none — all 4 checks pass)_

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Hardcoded password | Remove `admin_password`; set `disable_password_authentication = true` and supply SSH public key | [ ] |
| High | Resource reference bug | Align `azurerm_log_analytics_workspace` and diagnostic setting to use `azurerm_resource_group.this` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | No NSGs | Add NSG to `snet-app` restricting inbound to LB subnet only; add NSG to `snet-lb` | [ ] |
| Medium | No autoscale | Add `azurerm_monitor_autoscale_setting` with CPU-based scale-out/in rules | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` for SSH key and secret management | [ ] |
| Medium | No metric alerts | Add `azurerm_monitor_metric_alert` for VMSS CPU percentage | [ ] |
| Low | Redis private endpoint | Add `azurerm_private_endpoint` for Redis Cache | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

The zone-redundancy implementation is the purpose of this pattern and is correctly demonstrated: Standard LB with zone-pinned frontend, VMSS with `zone_balance = true`, Premium Redis with `zones`. However, the hardcoded `admin_password = "P@ssw0rd1234!"` in the VMSS resource is a **critical finding** that must be remediated before any deployment. There is also an apparent resource reference inconsistency between `azurerm_resource_group.this` (used for most resources) and `azurerm_resource_group.main` (referenced in the Log Analytics and diagnostic setting resources) — this will cause a Terraform plan error.
