# CAF Assessment — Azure Container Instances

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-container-instances/`
**Source:** https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ✅ Compliant | 4/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 17/28 checks passed (~61%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on container group
- Diagnostic settings to Log Analytics
- Native restart policy configured

### ❌ Gaps
- `ip_address_type = "Public"` — container group exposed to public internet without NSG or firewall
- No availability zone or multi-instance configuration
- No health probe for container readiness

---

## Security

### ✅ Compliant
- System-assigned managed identity
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- `ip_address_type = "Public"` — public IP exposure without firewall protection
- No NSG or firewall in front of public container endpoint
- No Key Vault for secret injection
- No VNet subnet delegation for container group

---

## Cost Optimization

### ✅ Compliant
- Pay-per-second billing (no idle cost)
- Configurable CPU and memory
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Restart policy configured
- Diagnostic settings on container group
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for container restart events

---

## Performance Efficiency

### ✅ Compliant
- Configurable CPU and memory allocation
- System-assigned identity for fast credential-free data access

### ❌ Gaps
- No multi-instance or load-balanced configuration
- Public IP increases latency vs private VNet access

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Public IP exposure | Change `ip_address_type` to `"Private"` with VNet subnet delegation or add NSG/firewall in front |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Key Vault | Add `azurerm_key_vault` + secret reference for container environment variables |
| Low | No health probe | Add `liveness_probe` and `readiness_probe` blocks to container resource |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~61% | Initial assessment. Public IP exposure is the primary security concern — should be private or firewall-protected. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
