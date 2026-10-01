# CAF Assessment — APIM Internal VNet

**Last assessed:** 2026-10-02
**Pattern:** `networking/apim-internal-vnet/`
**Source:** https://learn.microsoft.com/en-us/azure/api-management/api-management-using-with-internal-vnet
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/6 |

**Overall:** ⚠️ Partial — 16/32 checks passed (~50%)

---

## Reliability

### ✅ Compliant
- APIM deployed in Internal VNet mode (no public data plane exposure)
- System-assigned managed identity on APIM
- Dedicated subnet for APIM

### ❌ Gaps
- Diagnostic settings reference `azurerm_api_management.main` but resource is declared as `.this` — **deployment blocker**
- Developer_1 SKU is single-instance — no HA, no SLA
- No Application Gateway or WAF in front of internal APIM for external access

---

## Security

### ✅ Compliant
- Internal VNet mode — data plane not publicly exposed
- System-assigned managed identity
- Dedicated subnet for APIM isolation
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- No NSG on APIM subnet (required for Developer/Premium VNet modes)
- No custom domain or managed certificate
- Developer_1 SKU — no zone redundancy

---

## Cost Optimization

### ✅ Compliant
- Developer_1 SKU (cost-appropriate for sandbox)
- Log Analytics on PerGB2018
- System-assigned identity (no extra identity resource cost)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- Developer SKU has no SLA — production requires Premium (significant cost increase)

---

## Operational Excellence

### ✅ Compliant
- System-assigned managed identity on APIM
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — highest priority fix
- No monitor alert for APIM error rate or gateway availability
- No custom domain or certificate for internal consumers

---

## Performance Efficiency

### ✅ Compliant
- Internal VNet mode reduces network hops for private consumers
- Dedicated subnet for predictable network performance

### ❌ Gaps
- Developer_1 SKU: single unit, no scale-out
- No autoscale (Developer SKU does not support it)
- No Application Gateway for external consumer path

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_api_management.main` → `azurerm_api_management.this` in diagnostic settings |
| High | No NSG on subnet | Add `azurerm_network_security_group` with APIM-required inbound rules (port 3443 from ApiManagement service tag) + `azurerm_subnet_network_security_group_association` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No Application Gateway | Add `azurerm_application_gateway` (WAF_v2) for external access path to internal APIM |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for APIM requests and capacity |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% | Initial assessment. Internal VNet mode is correct architecture; NSG and diagnostic ref are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Internal VNet APIM **requires** an NSG on the subnet — without it, the gateway will not be fully operational.
- Required NSG inbound rules: port 3443 from `ApiManagement` service tag (management), port 443 from `VirtualNetwork` (gateway), port 6390 from `AzureLoadBalancer` (load balancer health probe).
