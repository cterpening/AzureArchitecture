# CAF Assessment — Private Link Service

**Last assessed:** 2026-10-02
**Pattern:** `networking/private-link-service/`
**Source:** https://learn.microsoft.com/en-us/azure/private-link/private-link-service-overview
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
- Log Analytics workspace deployed
- Diagnostic settings wired (reference to `azurerm_private_link_service.main`)

### ❌ Gaps
- `main.tf` is a stub — `azurerm_private_link_service`, ILB, and subnet resources all absent
- No VNet or subnet with `private_link_service_network_policies_disabled = true`
- No Standard ILB as frontend for Private Link Service

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present (via locals)

### ❌ Gaps
- Private Link Service resource not defined — security posture unknown
- No VNet or subnet (`private_link_service_network_policies_disabled` not configured)
- No ILB frontend — Private Link Service has no backend
- No consumer connection approval policy defined

---

## Cost Optimization

### ✅ Compliant
- Private Link Service itself has low direct cost
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- ILB + backend compute cost not accounted for

---

## Operational Excellence

### ✅ Compliant
- UAI and LAW wired in `main.tf`
- All 6 CAF tags present

### ❌ Gaps
- Core resource (`azurerm_private_link_service`) absent
- No connection approval workflow defined
- No monitor alert for pending connection requests

---

## Performance Efficiency

### ✅ Compliant
- Private Link Service enables consumer-side private connectivity without VNet peering

### ❌ Gaps
- No resources implemented
- No ILB for load-balanced backend

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_virtual_network`, `azurerm_subnet` (`private_link_service_network_policies_disabled = true`), `azurerm_lb` (Standard ILB), `azurerm_private_link_service` with NAT IP config pointing to ILB frontend |
| High | No consumer approval | Add `auto_approval_subscription_ids` or `visibility_subscription_ids` to control which subscriptions can connect |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | UAI not wired | Attach UAI to backend compute resources once added |
| Low | No connection alert | Add `azurerm_monitor_metric_alert` for pending Private Link connection requests |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~36% | Initial assessment. Stub pattern — Private Link Service and ILB resources not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Private Link Service requires a subnet with `private_link_service_network_policies_disabled = true` — this is distinct from private endpoint network policies.
- The standard architecture is: backend compute → Standard ILB → Private Link Service → consumer Private Endpoint. All three middle components need to be in the Terraform.
