# CAF Assessment — Azure VMSS Autoscale

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-vmss-autoscale/`
**Source:** https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-autoscale-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ✅ Compliant | 5/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 6/7 |

**Overall:** ⚠️ Partial — 23/33 checks passed (~70%)

---

## Reliability

### ✅ Compliant
- VMSS with autoscale (CPU 75%/25% thresholds, 1–10 instances)
- System-assigned managed identity
- Diagnostic settings to Log Analytics
- Scale-out and scale-in rules with cooldowns

### ❌ Gaps
- Hardcoded plain admin password — security risk
- No NSG on subnet — no inbound traffic filtering
- No availability zone configuration on VMSS

---

## Security

### ✅ Compliant
- System-assigned managed identity on VMSS
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Hardcoded plain admin password in variables — must use Key Vault or SSH key
- `disable_password_authentication = false` — password auth enabled
- No NSG on VMSS subnet
- No Key Vault for secret management

---

## Cost Optimization

### ✅ Compliant
- Full autoscale (1–10 instances based on CPU)
- Scale-in at 25% CPU threshold
- Scale-out/scale-in cooldowns prevent thrashing
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Autoscale rules fully defined with aggregation and cooldowns
- System-assigned identity
- Diagnostic settings on VMSS
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for scale failures or instance health

---

## Performance Efficiency

### ✅ Compliant
- Full metric-based autoscale (CPU-driven scale-out/scale-in)
- Configurable VM size
- Scale cooldowns prevent oscillation
- 1–10 instance range allows significant burst capacity

### ❌ Gaps
- No availability zone spreading — all instances may land in same AZ

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Plain admin password | Replace admin password with SSH key (`admin_ssh_key` block) and `disable_password_authentication = true`; or use Key Vault reference |
| High | No NSG | Add `azurerm_network_security_group` + `azurerm_subnet_network_security_group_association` with appropriate inbound rules |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No AZ spreading | Add `zones = ["1","2","3"]` to VMSS resource for AZ distribution |
| Low | No scale alert | Add `azurerm_monitor_metric_alert` for autoscale failures |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% | Initial assessment. Autoscale rules are well-defined; plain admin password and missing NSG are primary security gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
